from orders import total


def test_empty_order():
    assert total([]) == 0


def test_one_line():
    assert total([(2, 5)]) == 10


def test_many_lines():
    assert total([(2, 5), (1, 3)]) == 13
