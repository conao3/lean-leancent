use leancents::{allocate, format, mk_rate, percent, usd, Int, Nat, RoundingMode};

fn main() {
    let ten_cents = usd(Int::from(10));
    let weights: Vec<Nat> = [1_u64, 1, 1, 1, 1, 1, 1, 1, 1, 91]
        .into_iter()
        .map(Nat::from)
        .collect();
    let shares = allocate(ten_cents, weights).expect("valid allocation");
    let formatted: Vec<String> = shares.into_iter().map(format).collect();
    println!("allocate $0.10 by [1..1, 91]: {formatted:?}");

    let two_dollars = usd(Int::from(200));
    let tax_rate = mk_rate(Nat::from(825_u64), Nat::from(2_u64));
    let tax_even = percent(two_dollars.clone(), tax_rate.clone(), RoundingMode::HalfEven);
    let tax_up = percent(two_dollars, tax_rate, RoundingMode::HalfUp);
    println!(
        "8.25% of $2.00: halfEven={}, halfUp={}",
        format(tax_even),
        format(tax_up)
    );
}
