use leancents_rust::generated::leancents as lc;
use leanfran::runtime as rt;

fn main() {
    let weights: Vec<rt::Nat> = [1_u64, 1, 1, 1, 1, 1, 1, 1, 1, 91]
        .into_iter()
        .map(rt::Nat::from)
        .collect();
    let shares = lc::allocate_q(lc::usd(rt::Int::from(10)), weights).expect("positive weights");
    let formatted: Vec<String> = shares.into_iter().map(lc::format).collect();
    println!("allocate $0.10 by [1..1, 91]: {formatted:?}");

    let rate = lc::mk_rate(rt::Nat::from(825_u64), rt::Nat::from(2_u64));
    let tax_even = lc::percent(
        lc::usd(rt::Int::from(200)),
        rate.clone(),
        lc::LeanCentsRoundingMode::HalfEven,
    );
    let tax_up = lc::percent(
        lc::usd(rt::Int::from(200)),
        rate,
        lc::LeanCentsRoundingMode::HalfUp,
    );
    println!(
        "8.25% of $2.00: halfEven={}, halfUp={}",
        lc::format(tax_even),
        lc::format(tax_up)
    );
}
