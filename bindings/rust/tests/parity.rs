use leancents::generated::leancents as lc;
use leanfran::runtime as rt;
use serde::Deserialize;

#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Fixtures {
    allocate: Vec<AllocateCase>,
    split: Vec<SplitCase>,
    div: Vec<DivCase>,
    percent: Vec<PercentCase>,
    arithmetic: Vec<ArithmeticCase>,
    total: Vec<TotalCase>,
    format: Vec<FormatCase>,
}

#[derive(Deserialize)]
struct AllocateCase {
    name: String,
    currency: String,
    amount: String,
    weights: Vec<String>,
    expected: Option<Vec<String>>,
}

#[derive(Deserialize)]
struct SplitCase {
    name: String,
    currency: String,
    amount: String,
    k: String,
    expected: Option<Vec<String>>,
}

#[derive(Deserialize)]
struct DivCase {
    name: String,
    currency: String,
    amount: String,
    d: String,
    mode: String,
    expected: Option<String>,
}

#[derive(Deserialize)]
struct PercentCase {
    name: String,
    currency: String,
    amount: String,
    mantissa: String,
    exponent: String,
    mode: String,
    expected: String,
}

#[derive(Deserialize)]
struct ArithmeticCase {
    op: String,
    a: (String, String),
    b: (String, String),
    expected: Option<(String, String)>,
}

#[derive(Deserialize)]
struct TotalCase {
    currency: String,
    items: Vec<(String, String)>,
    expected: Option<String>,
}

#[derive(Deserialize)]
struct FormatCase {
    currency: String,
    amount: String,
    expected: String,
}

fn load_fixtures() -> Fixtures {
    let raw = include_str!("../../parity-cases.json");
    serde_json::from_str(raw).expect("valid parity-cases.json")
}

fn parse_currency(s: &str) -> lc::LeanCentsCurrency {
    match s {
        "USD" => lc::LeanCentsCurrency::USD,
        "JPY" => lc::LeanCentsCurrency::JPY,
        other => panic!("unexpected currency: {other}"),
    }
}

fn parse_mode(s: &str) -> lc::LeanCentsRoundingMode {
    match s {
        "halfEven" => lc::LeanCentsRoundingMode::HalfEven,
        "halfUp" => lc::LeanCentsRoundingMode::HalfUp,
        other => panic!("unexpected mode: {other}"),
    }
}

fn parse_int(s: &str) -> rt::Int {
    s.parse().expect("valid Int")
}

fn parse_nat(s: &str) -> rt::Nat {
    s.parse().expect("valid Nat")
}

#[test]
fn parity_allocate() {
    for tc in load_fixtures().allocate {
        let cur = parse_currency(&tc.currency);
        let m = lc::mk_money(cur, parse_int(&tc.amount));
        let ws: Vec<rt::Nat> = tc.weights.iter().map(|w| parse_nat(w)).collect();
        let res = lc::allocate_q(m, ws);
        match (res, tc.expected) {
            (None, None) => {}
            (Some(parts), Some(exp)) => {
                let got: Vec<String> = parts.iter().map(|p| p.amount.to_string()).collect();
                assert_eq!(got, exp, "case: {}", tc.name);
                assert!(parts.iter().all(|p| p.currency == cur), "case: {}", tc.name);
            }
            (got, exp) => panic!("case {}: got {got:?}, expected {exp:?}", tc.name),
        }
    }
}

#[test]
fn parity_split() {
    for tc in load_fixtures().split {
        let cur = parse_currency(&tc.currency);
        let m = lc::mk_money(cur, parse_int(&tc.amount));
        let res = lc::split_q(m, parse_nat(&tc.k));
        match (res, tc.expected) {
            (None, None) => {}
            (Some(parts), Some(exp)) => {
                let got: Vec<String> = parts.iter().map(|p| p.amount.to_string()).collect();
                assert_eq!(got, exp, "case: {}", tc.name);
            }
            (got, exp) => panic!("case {}: got {got:?}, expected {exp:?}", tc.name),
        }
    }
}

#[test]
fn parity_div() {
    for tc in load_fixtures().div {
        let m = lc::mk_money(parse_currency(&tc.currency), parse_int(&tc.amount));
        let res = lc::div_q(m, parse_nat(&tc.d), parse_mode(&tc.mode));
        let got = res.map(|r| r.amount.to_string());
        assert_eq!(got, tc.expected, "case: {}", tc.name);
    }
}

#[test]
fn parity_percent() {
    for tc in load_fixtures().percent {
        let m = lc::mk_money(parse_currency(&tc.currency), parse_int(&tc.amount));
        let r = lc::mk_rate(parse_nat(&tc.mantissa), parse_nat(&tc.exponent));
        let res = lc::percent(m, r, parse_mode(&tc.mode));
        assert_eq!(res.amount.to_string(), tc.expected, "case: {}", tc.name);
    }
}

#[test]
fn parity_arithmetic() {
    for tc in load_fixtures().arithmetic {
        let a = lc::mk_money(parse_currency(&tc.a.0), parse_int(&tc.a.1));
        let b = lc::mk_money(parse_currency(&tc.b.0), parse_int(&tc.b.1));
        let res = match tc.op.as_str() {
            "add" => lc::add_q(a, b),
            "sub" => lc::sub_q(a, b),
            other => panic!("unexpected op: {other}"),
        };
        match (res, tc.expected) {
            (None, None) => {}
            (Some(v), Some((exp_c, exp_a))) => {
                assert_eq!(v.currency, parse_currency(&exp_c));
                assert_eq!(v.amount.to_string(), exp_a);
            }
            (got, exp) => panic!("op {}: got {got:?}, expected {exp:?}", tc.op),
        }
    }
}

#[test]
fn parity_total() {
    for tc in load_fixtures().total {
        let items: Vec<lc::LeanCentsTaggedMoney> = tc
            .items
            .iter()
            .map(|(c, amt)| lc::mk_money(parse_currency(c), parse_int(amt)))
            .collect();
        let res = lc::total_q(parse_currency(&tc.currency), items);
        assert_eq!(res.map(|r| r.amount.to_string()), tc.expected);
    }
}

#[test]
fn parity_format() {
    for tc in load_fixtures().format {
        let m = lc::mk_money(parse_currency(&tc.currency), parse_int(&tc.amount));
        assert_eq!(lc::format(m), tc.expected);
    }
}

#[test]
fn boundary_checks() {
    assert!("-1".parse::<rt::Nat>().is_err());
    assert!(lc::add_q(lc::usd(rt::Int::from(10)), lc::jpy(rt::Int::from(10))).is_none());
    assert!(lc::split_q(lc::usd(rt::Int::from(10)), rt::Nat::from(0_u64)).is_none());
}

#[test]
fn large_4096_stack_safe() {
    let n: usize = 4096;
    let items: Vec<lc::LeanCentsTaggedMoney> = (0..n)
        .map(|i| {
            let v: i64 = (if i % 3 == 0 { -1 } else { 1 }) * ((i + 1) as i64);
            lc::usd(rt::Int::from(v))
        })
        .collect();
    let expected_sum: i64 = (0..n)
        .map(|i| (if i % 3 == 0 { -1 } else { 1 }) * ((i + 1) as i64))
        .sum();
    let mut late_mismatch = items.clone();
    late_mismatch[n - 1] = lc::jpy(rt::Int::from(1));

    let res = lc::total_q(lc::LeanCentsCurrency::USD, items).expect("total 4096");
    assert_eq!(res.currency, lc::LeanCentsCurrency::USD);
    assert_eq!(res.amount.to_string(), expected_sum.to_string());
    assert!(lc::total_q(lc::LeanCentsCurrency::USD, late_mismatch).is_none());

    let ws_u64: Vec<u64> = (0..n)
        .map(|i| if i % 7 == 0 { 0 } else { ((i % 5) + 1) as u64 })
        .collect();
    let total_w: u64 = ws_u64.iter().sum();
    let ws: Vec<rt::Nat> = ws_u64.iter().map(|&w| rt::Nat::from(w)).collect();
    let shares = lc::allocate_q(lc::usd(rt::Int::from(-100000)), ws).expect("allocate 4096");
    assert_eq!(shares.len(), n);
    let mut rem = total_w;
    for (w, s) in ws_u64.iter().zip(shares.iter()) {
        let rem_next = rem - w;
        let expected = -(((100000_u64 * rem) / total_w - (100000_u64 * rem_next) / total_w) as i64);
        assert_eq!(s.currency, lc::LeanCentsCurrency::USD);
        assert_eq!(s.amount.to_string(), expected.to_string());
        rem = rem_next;
    }
    let tot = lc::total_q(lc::LeanCentsCurrency::USD, shares).expect("allocate total");
    assert_eq!(tot.amount.to_string(), "-100000");

    let parts =
        lc::split_q(lc::usd(rt::Int::from(-100000)), rt::Nat::from(n as u64)).expect("split 4096");
    assert_eq!(parts.len(), n);
    let q = -(100000_i64 / (n as i64));
    let r = 100000_usize % n;
    for (i, p) in parts.iter().enumerate() {
        assert_eq!(p.currency, lc::LeanCentsCurrency::USD);
        let exp = if i < r { q - 1 } else { q };
        assert_eq!(p.amount.to_string(), exp.to_string());
    }
    let split_tot = lc::total_q(lc::LeanCentsCurrency::USD, parts).expect("split total");
    assert_eq!(split_tot.amount.to_string(), "-100000");
}
