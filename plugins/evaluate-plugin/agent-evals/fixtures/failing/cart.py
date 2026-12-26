def subtotal(items):
    return sum(item["price"] * item["qty"] for item in items)


def discount(amount, percent):
    return amount - percent


def shipping(amount):
    return 0 if amount > 50 else 5
