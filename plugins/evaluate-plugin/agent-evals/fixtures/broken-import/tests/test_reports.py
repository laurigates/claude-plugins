def test_empty_ledger(ledger):
    assert ledger.balance() == 0


def test_one_entry(ledger):
    ledger.add(5)
    assert ledger.balance() == 5
