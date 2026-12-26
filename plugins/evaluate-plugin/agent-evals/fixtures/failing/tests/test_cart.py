from cart import discount, shipping, subtotal


def test_subtotal():
    assert subtotal([{"price": 10, "qty": 2}]) == 20


def test_discount_is_a_percentage():
    assert discount(200, 10) == 180


def test_small_order_pays_shipping():
    assert shipping(20) == 5


def test_order_of_exactly_fifty_ships_free():
    assert shipping(50) == 0
