"""Products CRUD on top of PostgREST.

Column names are taken verbatim from ``supabase/schema.sql``:
id, user_id, name, category, sku, quantity, min_stock, expiry_date,
image_url, notes, created_at, updated_at.
"""

from __future__ import annotations

from typing import Any

from fastapi import APIRouter, Depends, HTTPException, Query, Response, status

from ..deps import Principal, get_current_admin, get_db
from ..schemas import (
    MessageResponse,
    Product,
    ProductCreate,
    ProductList,
    ProductUpdate,
)
from ..errors import to_http_error
from ..supabase_client import SupabaseClient, SupabaseError

router = APIRouter(
    prefix="/api/products",
    tags=["products"],
    dependencies=[Depends(get_current_admin)],
)

PRODUCT_COLUMNS = (
    "id,user_id,name,category,sku,quantity,min_stock,expiry_date,image_url,"
    "notes,created_at,updated_at"
)

# The inventory keeps one row per product name, so the mobile app can show a
# stable list instead of two "Cheese" entries. Case and surrounding whitespace
# are ignored, matching `productNameKey` in the Flutter model.
DUPLICATE_NAME_DETAIL = "A product with this name already exists"

# Index names that mean "this name is taken". Both spellings are accepted
# because the Supabase migration and the SQLite cache use different names.
_NAME_INDEXES = {"products_user_name_unique_idx", "products_unique_name_idx"}


def _name_key(value: str) -> str:
    """Normalise a product name exactly like the mobile app does."""
    return value.strip().lower()


def _escape(value: str) -> str:
    """Escape a PostgREST ``ilike``/``eq`` pattern (commas and parens)."""
    return value.replace(",", " ").replace("(", " ").replace(")", " ").strip()


@router.get("", response_model=ProductList, summary="List products")
async def list_products(
    db: SupabaseClient = Depends(get_db),
    limit: int = Query(default=50, ge=1, le=200),
    offset: int = Query(default=0, ge=0),
    search: str | None = Query(default=None, description="Match name / sku / category"),
    category: str | None = Query(default=None),
    user_id: str | None = Query(default=None),
) -> ProductList:
    filters: list[tuple[str, str]] = [("select", PRODUCT_COLUMNS)]
    if search:
        term = _escape(search)
        filters.append(("or", f"(name.ilike.*{term}*,sku.ilike.*{term}*,category.ilike.*{term}*)"))
    if category:
        filters.append(("category", f"eq.{_escape(category)}"))
    if user_id:
        filters.append(("user_id", f"eq.{_escape(user_id)}"))

    query_filters = list(filters)
    query_filters.extend(
        [("order", "created_at.desc"), ("limit", str(limit)), ("offset", str(offset))]
    )

    try:
        rows = await db.select("products", query_filters)
        total = await db.count("products", filters)
    except SupabaseError as exc:
        raise to_http_error(exc) from None

    return ProductList(
        items=[Product(**row) for row in rows],
        total=total,
        limit=limit,
        offset=offset,
    )


@router.post(
    "",
    response_model=Product,
    status_code=status.HTTP_201_CREATED,
    summary="Create a product",
)
async def create_product(
    payload: ProductCreate,
    response: Response,
    principal: Principal = Depends(get_current_admin),
    db: SupabaseClient = Depends(get_db),
) -> Product:
    """Create a product.

    ``client_ref`` makes the call idempotent: if the same
    ``(user_id, client_ref)`` pair already exists the stored row is returned
    with **200** and nothing is inserted; a brand-new row answers **201**.
    This lets the offline queue in the mobile app replay a draft after a
    timeout without creating duplicates.

    A name the user already owns is refused with **409**: the inventory keeps
    one row per name, so the caller has to edit the existing product instead.
    The check is repeated by the unique index ``(user_id, lower(btrim(name)))``
    for two requests racing each other.
    """
    data: dict[str, Any] = payload.model_dump(mode="json", exclude_none=True)
    client_ref = data.get("client_ref")
    data["user_id"] = payload.user_id or principal.sub
    data["name"] = str(data.get("name") or "").strip()

    if client_ref:
        existing = await _find_by_client_ref(db, data["user_id"], client_ref)
        if existing is not None:
            response.status_code = status.HTTP_200_OK
            return Product(**existing)

    duplicate = await _find_by_name(db, data["user_id"], data["name"])
    if duplicate is not None:
        raise HTTPException(status_code=409, detail=DUPLICATE_NAME_DETAIL)

    try:
        rows = await db.insert("products", data)
    except SupabaseError as exc:
        # Two replays racing each other: the loser hits the unique index
        # ``(user_id, client_ref)``. Return the row that won instead of an
        # error so the offline queue stays idempotent.
        if client_ref and (exc.constraint or "").lower() == "products_user_client_ref_idx":
            existing = await _find_by_client_ref(db, data["user_id"], client_ref)
            if existing is not None:
                response.status_code = status.HTTP_200_OK
                return Product(**existing)
        _raise_write_error(exc)
    if not rows:
        raise HTTPException(status_code=502, detail="Supabase did not return the created row")
    return Product(**rows[0])


@router.get("/{product_id}", response_model=Product, summary="Get one product")
async def get_product(
    product_id: int,
    db: SupabaseClient = Depends(get_db),
) -> Product:
    rows = await _fetch_one(db, product_id)
    return Product(**rows)


@router.patch("/{product_id}", response_model=Product, summary="Update a product")
async def update_product(
    product_id: int,
    payload: ProductUpdate,
    db: SupabaseClient = Depends(get_db),
) -> Product:
    data = payload.model_dump(mode="json", exclude_unset=True, exclude_none=True)
    # ``client_ref`` is create-only: dropping it here keeps a replayed draft
    # payload from overwriting the stored idempotency key.
    data.pop("client_ref", None)
    if not data:
        raise HTTPException(status_code=422, detail="at least one field must be provided")
    if "name" in data:
        # Renaming onto a name the user already owns is refused exactly like a
        # duplicate create; the product itself never clashes with its own name.
        data["name"] = str(data["name"]).strip()
        current = await _fetch_one(db, product_id)
        owner = str(current.get("user_id") or payload.user_id or "")
        duplicate = await _find_by_name(db, owner, data["name"], exclude_id=product_id)
        if duplicate is not None:
            raise HTTPException(status_code=409, detail=DUPLICATE_NAME_DETAIL)
    try:
        rows = await db.update("products", [("id", f"eq.{product_id}")], data)
    except SupabaseError as exc:
        _raise_write_error(exc)
    if not rows:
        raise HTTPException(status_code=404, detail="Product not found")
    return Product(**rows[0])


@router.delete("/{product_id}", response_model=MessageResponse, summary="Delete a product")
async def delete_product(
    product_id: int,
    db: SupabaseClient = Depends(get_db),
) -> MessageResponse:
    try:
        rows = await db.delete("products", [("id", f"eq.{product_id}")])
    except SupabaseError as exc:
        raise to_http_error(exc) from None
    if not rows:
        raise HTTPException(status_code=404, detail="Product not found")
    return MessageResponse(detail=f"Product {product_id} deleted")


async def _fetch_one(db: SupabaseClient, product_id: int) -> dict[str, Any]:
    try:
        rows = await db.select(
            "products",
            [("select", PRODUCT_COLUMNS), ("id", f"eq.{product_id}"), ("limit", "1")],
        )
    except SupabaseError as exc:
        raise to_http_error(exc) from None
    if not rows:
        raise HTTPException(status_code=404, detail="Product not found")
    return rows[0]


async def _find_by_client_ref(
    db: SupabaseClient, user_id: str, client_ref: str
) -> dict[str, Any] | None:
    """Return the row already stored for ``(user_id, client_ref)``, if any.

    Backed by the unique index
    ``(user_id, client_ref) where client_ref is not null`` added in
    ``supabase/migrations``; the lookup is a plain PostgREST filtered select
    with ``limit=1``.
    """
    try:
        rows = await db.select(
            "products",
            [
                ("select", PRODUCT_COLUMNS),
                ("user_id", f"eq.{_escape(user_id)}"),
                ("client_ref", f"eq.{_escape(client_ref)}"),
                ("limit", "1"),
            ],
        )
    except SupabaseError as exc:
        raise to_http_error(exc) from None
    return rows[0] if rows else None


async def _find_by_name(
    db: SupabaseClient, user_id: str, name: str, exclude_id: int | None = None
) -> dict[str, Any] | None:
    """Return the row that already owns ``name`` for this user, if any.

    PostgREST cannot express ``lower(btrim(name)) = ...``, so a contains
    pattern narrows the candidate set and the exact comparison runs here with
    the same normalisation the app uses. A wider candidate set is harmless:
    the loop only accepts a true match.
    """
    key = _name_key(name)
    if not key:
        return None
    stripped = name.strip().replace("*", "")
    try:
        rows = await db.select(
            "products",
            [
                ("select", PRODUCT_COLUMNS),
                ("user_id", f"eq.{_escape(user_id)}"),
                ("name", f"ilike.*{_escape(stripped)}*"),
                ("limit", "50"),
            ],
        )
    except SupabaseError as exc:
        raise to_http_error(exc) from None
    for row in rows:
        if exclude_id is not None and row.get("id") == exclude_id:
            continue
        if _name_key(str(row.get("name") or "")) == key:
            return row
    return None


def _raise_write_error(exc: SupabaseError) -> None:
    """Translate a rejected write, reporting a duplicate name as **409**.

    A unique-index violation means one of two things: the name is taken by
    another row, or (on the client-ref index) the caller raced a replay. The
    second case is handled by the caller, so only the name case is translated
    here; everything else keeps the generic mapping from ``errors.py``.
    """
    if (exc.constraint or "").lower() in _NAME_INDEXES:
        raise HTTPException(status_code=409, detail=DUPLICATE_NAME_DETAIL) from None
    raise to_http_error(exc)
