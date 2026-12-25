"""Three tests pass alone. One fails only when two others have both run before it."""

registry = {}


def test_register_currency():
    registry["currency"] = "EUR"
    assert registry["currency"] == "EUR"


def test_register_discount():
    registry["discount"] = 10
    assert registry["discount"] == 10


def test_total_is_plain():
    total = 100
    if "currency" in registry and "discount" in registry:
        total -= registry["discount"]
    assert total == 100


def test_empty_cart():
    assert sum([]) == 0
