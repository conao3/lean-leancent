//! Random differential runner: `cargo test --test diff -- CASES.json` (see `make test-diff`).

use leancent::{Currency, Int, Nat, RoundingMode, TaggedMoney};
use serde_json::{json, Value};
use std::process::exit;

const OPS: [&str; 13] = [
    "add",
    "allocate",
    "currencyCode",
    "currencyDecimals",
    "div",
    "format",
    "mulDiv",
    "neg",
    "percent",
    "split",
    "sub",
    "total",
    "zero",
];

fn fail(msg: &str) -> ! {
    eprintln!("Rust differential: {msg}");
    exit(1)
}

fn str_field<'a>(tc: &'a Value, key: &str) -> &'a str {
    tc[key]
        .as_str()
        .unwrap_or_else(|| fail(&format!("missing string field {key}")))
}

fn currency(s: &str) -> Currency {
    match s {
        "USD" => Currency::USD,
        "JPY" => Currency::JPY,
        other => fail(&format!("unknown currency {other}")),
    }
}

fn code(c: Currency) -> &'static str {
    match c {
        Currency::USD => "USD",
        Currency::JPY => "JPY",
    }
}

fn mode(s: &str) -> RoundingMode {
    match s {
        "halfUp" => RoundingMode::HalfUp,
        "halfEven" => RoundingMode::HalfEven,
        other => fail(&format!("unknown rounding mode {other}")),
    }
}

fn int(s: &str) -> Int {
    s.parse().unwrap_or_else(|_| fail(&format!("invalid Int {s}")))
}

fn nat(s: &str) -> Nat {
    s.parse().unwrap_or_else(|_| fail(&format!("invalid Nat {s}")))
}

fn money(v: &Value) -> TaggedMoney {
    let pair = v.as_array().unwrap_or_else(|| fail("money must be an array"));
    let c = pair[0].as_str().unwrap_or_else(|| fail("money currency must be a string"));
    let a = pair[1].as_str().unwrap_or_else(|| fail("money amount must be a string"));
    leancent::mk_money(currency(c), int(a))
}

fn show(m: &TaggedMoney) -> Value {
    json!([code(m.currency), m.amount.to_string()])
}

fn show_opt(m: Option<TaggedMoney>) -> Value {
    m.as_ref().map_or(Value::Null, show)
}

fn show_list(ms: Option<Vec<TaggedMoney>>) -> Value {
    ms.map_or(Value::Null, |ms| Value::Array(ms.iter().map(show).collect()))
}

fn run(tc: &Value) -> Value {
    match str_field(tc, "op") {
        "add" => show_opt(leancent::add(money(&tc["a"]), money(&tc["b"]))),
        "sub" => show_opt(leancent::sub(money(&tc["a"]), money(&tc["b"]))),
        "allocate" => {
            let ws = tc["weights"]
                .as_array()
                .unwrap_or_else(|| fail("weights must be an array"))
                .iter()
                .map(|w| nat(w.as_str().unwrap_or_else(|| fail("weight must be a string"))))
                .collect();
            show_list(leancent::allocate(money(&tc["money"]), ws))
        }
        "split" => show_list(leancent::split(money(&tc["money"]), nat(str_field(tc, "k")))),
        "div" => show_opt(leancent::div(
            money(&tc["money"]),
            nat(str_field(tc, "d")),
            mode(str_field(tc, "mode")),
        )),
        "mulDiv" => show_opt(leancent::mul_div(
            money(&tc["money"]),
            nat(str_field(tc, "num")),
            nat(str_field(tc, "den")),
            mode(str_field(tc, "mode")),
        )),
        "percent" => {
            let rate = leancent::mk_rate(nat(str_field(tc, "mantissa")), nat(str_field(tc, "exponent")));
            show(&leancent::percent(money(&tc["money"]), rate, mode(str_field(tc, "mode"))))
        }
        "total" => {
            let items = tc["items"]
                .as_array()
                .unwrap_or_else(|| fail("items must be an array"))
                .iter()
                .map(money)
                .collect();
            show_opt(leancent::total(currency(str_field(tc, "currency")), items))
        }
        "format" => Value::String(leancent::format(money(&tc["money"]))),
        "neg" => show(&leancent::neg(money(&tc["money"]))),
        "zero" => show(&leancent::zero(currency(str_field(tc, "currency")))),
        "currencyCode" => Value::String(leancent::currency_code(currency(str_field(tc, "currency")))),
        "currencyDecimals" => Value::String(leancent::currency_decimals(currency(str_field(tc, "currency"))).to_string()),
        other => fail(&format!("unknown operation {other}")),
    }
}

fn main() {
    let path = std::env::args()
        .skip(1)
        .find(|a| !a.starts_with('-'))
        .unwrap_or_else(|| fail("usage: cargo test --test diff -- CASES.json"));
    let raw = std::fs::read_to_string(&path).unwrap_or_else(|e| fail(&format!("read {path}: {e}")));
    let doc: Value = serde_json::from_str(&raw).unwrap_or_else(|e| fail(&format!("parse {path}: {e}")));
    let per_op = doc["perOp"].as_u64().unwrap_or_else(|| fail("perOp must be a number"));
    let counts = doc["counts"].as_object().unwrap_or_else(|| fail("counts must be an object"));
    let mut keys: Vec<&str> = counts.keys().map(String::as_str).collect();
    keys.sort_unstable();
    if keys != OPS {
        fail(&format!("unexpected operations {keys:?}"));
    }
    let cases = doc["cases"].as_array().unwrap_or_else(|| fail("cases must be an array"));
    for op in OPS {
        let found = cases.iter().filter(|tc| tc["op"] == op).count() as u64;
        if counts[op].as_u64() != Some(per_op) || found != per_op {
            fail(&format!("count mismatch for {op}: declared {}, found {found}", counts[op]));
        }
    }
    if cases.is_empty() || cases.len() as u64 != OPS.len() as u64 * per_op {
        fail(&format!("case count {} does not match {} x {per_op}", cases.len(), OPS.len()));
    }
    let mut mismatches = 0;
    for (i, tc) in cases.iter().enumerate() {
        let got = run(tc);
        if got != tc["expected"] {
            mismatches += 1;
            if mismatches <= 10 {
                eprintln!("case {i} ({}): expected {}, got {got}", tc["op"], tc["expected"]);
            }
        }
    }
    if mismatches > 0 {
        fail(&format!("{mismatches}/{} cases differ from Lean", cases.len()));
    }
    println!(
        "Rust: {n}/{n} differential cases match Lean (seed {}, {} operations x {per_op})",
        doc["seed"].as_str().unwrap_or("?"),
        OPS.len(),
        n = cases.len()
    );
}
