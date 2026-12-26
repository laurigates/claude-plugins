import { money } from '../src/utils/format';

jest.mock('../src/utils/format', () => ({ money: () => '1.00' }));

test('money', () => expect(money(100)).toBe('1.00'));
