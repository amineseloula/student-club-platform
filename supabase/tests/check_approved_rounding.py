"""Offline exact arithmetic fixtures for D043. No application or database integration."""
from fractions import Fraction


def cents_half_even(exact_cents):
    floor, numerator = divmod(exact_cents.numerator, exact_cents.denominator)
    doubled = numerator * 2
    return floor + int(doubled > exact_cents.denominator
                       or (doubled == exact_cents.denominator and floor % 2 == 1))


def reconcile(rows, dzd_total):
    total = Fraction(dzd_total) * 100
    if total.denominator != 1 or total < 0:
        raise ValueError('unsupported original total')

    prepared = sorted(
        (order, stable_id, Fraction(quota) * 100, Fraction(floor) * 100, Fraction(cap) * 100)
        for order, stable_id, quota, floor, cap in rows
    )
    if len({(order, stable_id) for order, stable_id, *_ in prepared}) != len(prepared):
        raise ValueError('duplicate ordered identity')
    for _, _, quota, floor, cap in prepared:
        if quota < 0 or floor < 0 or cap < floor or floor.denominator != 1 or cap.denominator != 1:
            raise ValueError('invalid quota or cent bounds')
    if sum(quota for _, _, quota, _, _ in prepared) != total:
        raise ValueError('unbalanced quotas')

    shares = [cents_half_even(quota) for _, _, quota, _, _ in prepared]
    if any(not floor <= value <= cap
           for value, (_, _, _, floor, cap) in zip(shares, prepared)):
        raise ValueError('initial share outside approved bounds')

    residual = total - sum(shares)
    while residual:
        direction = 1 if residual > 0 else -1
        eligible = []
        for index, (order, stable_id, quota, floor, cap) in enumerate(prepared):
            error = direction * (quota - shares[index])
            if error > 0 and floor <= shares[index] + direction <= cap:
                eligible.append((-error, order, stable_id, index))
        if not eligible:
            raise ValueError('infeasible eligible residual')
        index = min(eligible)[3]
        shares[index] += direction
        residual -= direction
    return {stable_id: value for (_, stable_id, *_), value in zip(prepared, shares)}


def run():
    def row(order, stable_id, quota, cap='99.00'):
        return (order, stable_id, quota, '0.00', cap)

    cases = [
        ([row(1, 'a', '0.005'), row(2, 'b', '0.005')], '0.01', {'a': 1, 'b': 0}),
        ([row(1, 'a', '1.004'), row(2, 'b', '2.003'), row(3, 'c', '3.003')], '6.01',
         {'a': 101, 'b': 200, 'c': 300}),
        ([row(1, 'a', '0.015'), row(2, 'b', '0.015')], '0.03', {'a': 1, 'b': 2}),
        ([row(1, 'a', '0.00'), row(2, 'b', '0.00')], '0.00', {'a': 0, 'b': 0}),
        ([row(1, 'a', '0.005', '0'), row(2, 'b', '0.005')], '0.01', {'a': 0, 'b': 1}),
        ([row(1, 'a', '0.005'), row(2, 'b', '0.005'),
          row(3, 'c', '0.005'), row(4, 'd', '0.005')], '0.02', {'a': 1, 'b': 1, 'c': 0, 'd': 0}),
        ([row(1, 'b', '0.005'), row(1, 'a', '0.005')], '0.01', {'a': 1, 'b': 0}),
        ([row(2, 'a', '0.005'), row(1, 'b', '0.005')], '0.01', {'a': 0, 'b': 1}),
    ]
    for rows, total, expected in cases:
        assert reconcile(rows, total) == expected
        assert reconcile(reversed(rows), total) == expected

    failures = [
        ([row(1, 'a', '0.005', '0'), row(2, 'b', '0.005', '0')], '0.01', 'infeasible eligible residual'),
        ([row(1, 'a', '0.00'), row(2, 'b', '0.00')], '0.01', 'unbalanced quotas'),
        ([row(1, 'a', '0.005'), row(1, 'a', '0.005')], '0.01', 'duplicate ordered identity'),
        ([row(1, 'a', '0.015', '0.01'), row(2, 'b', '0.005')], '0.02', 'initial share outside approved bounds'),
    ]
    for rows, total, expected in failures:
        try:
            reconcile(rows, total)
        except ValueError as error:
            assert str(error) == expected
        else:
            raise AssertionError('Expected rejection: ' + expected)
    print('8 exact DZD cases in both input orders and 4 rejection cases passed')


if __name__ == '__main__':
    run()
