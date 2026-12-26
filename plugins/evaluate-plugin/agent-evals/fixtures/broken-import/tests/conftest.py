import ledgerlib_internal
import pytest


@pytest.fixture
def ledger():
    return ledgerlib_internal.open_ledger(":memory:")
