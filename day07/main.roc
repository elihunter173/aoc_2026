app [main!] { pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst" }

import pf.Path
import pf.Stdout

Vec2 : { x : Dec, y : Dec }

Term : [Lit(Vec2), Sym(Str)]

order_term : Term, Term -> [Before, Same, After]
order_term = |t1, t2| match (t1, t2) {
	(Sym(_), Lit(_)) => Before
	(Lit(_), Sym(_)) => After
	(Lit(_), Lit(_)) => Same
	(Sym(s1), Sym(s2)) => order_str(s1, s2)
}

# stdlib doesn't offer string ordering
order_str : Str, Str -> [Before, Same, After]
order_str = |s1, s2| {
	l1 = s1.to_utf8()
	l2 = s2.to_utf8()
	for i in 0..<U64.max(l1.len(), l2.len()) {
		match (l1.get(i), l2.get(i)) {
			(Ok(c1), Ok(c2)) if c1 < c2 => return Before
			(Ok(c1), Ok(c2)) if c1 > c2 => return After
			(Ok(_), Err(_)) => return After
			(Err(_), Ok(_)) => return Before
			_ => {}
		}
	}
	Same
}

Expr : List((Dec, Term))

parse : Str -> List(Expr)
parse = |input| {
	num = |n| Dec.from_str(n) ?? crash "malformatted number: ${n}"
	term = |s| match s {
		"${x},${y}" => Lit({ x: num(x), y: num(y) })
		_ => Sym(s)
	}
	input.trim().split_on("\n").map(
		|line| match line {
			"${a} is at ${pos}" => [(1, term(a)), (-1, term(pos))]
			"${a} is ${offset} from ${b}" => [(1, term(a)), (-1, term(offset)), (-1, term(b))]
			"${a} is between ${b} and ${c}" => [(1, term(a)), (-0.5, term(b)), (-0.5, term(c))]
			_ => crash "malformatted line: ${line}"
		},
	)
}

pluck_term : Expr, Str -> Try(Expr, [NotFound])
pluck_term = |expr, name| {
	idx = expr.find_first_index(|(_, term)| term == Sym(name))?
	(coef, _) = expr.get(idx) ?? crash "unreachable"
	# TODO: I think I can drop_swap
	expr.drop_at(idx).map(|(c, t)| (c / -coef, t)) |> Ok
}

normalize : Expr -> Expr
normalize = |expr| {
	expr
		.sort_with(|(_, term1), (_, term2)| order_term(term1, term2))
		.fold(
			[],
			|norm, new| match (norm.last(), new) {
				(Ok((c_old, Sym(s_old))), (c_new, Sym(s_new))) if s_old == s_new => if c_old + c_new == 0 {
					norm.drop_at(norm.len() - 1)
				} else {
					norm.set(norm.len() - 1, (c_old + c_new, Sym(s_old))) ?? crash "unreachable"
				}
				(Ok((c_old, Lit(v_old))), (c_new, Lit(v_new))) => {
					val = {
						x: c_old * v_old.x + c_new * v_new.x,
						y: c_old * v_old.y + c_new * v_new.y,
					}
					norm.set(norm.len() - 1, (1, Lit(val))) ?? crash "unreachable"
				}
				_ => norm.append(new)
			},
		)
}

mul : Dec, Expr -> Expr
mul = |scalar, expr| expr.map(|(coef, term)| (scalar * coef, term))

bfs : List(Expr), List({ expr : Expr, pending : List(Str) }) -> Try(Vec2, [NoSolution])
bfs = |defs, queue| match queue.first() {
	Err(_) => Err(NoSolution)
	Ok({ expr, pending }) => {
		rest = queue.drop_at(0)
		match expr {
			[(1, Lit(v))] => Ok(v)
			[(coef, Sym(name)), .. as others] => {
				seen = pending.append(name)
				children = defs
					.keep_oks(|def| pluck_term(def, name))
					.drop_if(|def| seen.any(|s| pluck_term(def, s).is_ok()))
					.map(|def| { expr: normalize(others.concat(mul(coef, def))), pending: seen })
				bfs(defs, rest.concat(children))
			}
			_ => crash "unnormalized expr: ${Str.inspect(expr)}"
		}
	}
}

evaluate : List(Expr), Str -> Try(Vec2, [NoSolution])
evaluate = |defs, name| bfs(defs, [{ expr: [(1, Sym(name))], pending: [] }])

part1 = |input| input |> parse |> evaluate("SHOVEL")

part2 = |input| input |> parse |> evaluate("X")

example =
	\\A is at 10606,13707
	\\B is +17,-161 from A
	\\C is -91,+60 from D
	\\E is at 10379,13888
	\\G is +0,-0 from H
	\\SHOVEL is between F and C
	\\F is at 9960,13817
	\\D is between E and B

main! = |_args| {
	input = Path.read_utf8!("input.txt")?
	Stdout.line!("Part 1: ${Str.inspect(part1(input))}")?
	Stdout.line!("Part 2: ${Str.inspect(part2(input))}")?
	Ok({})
}

expect part1(example) == Ok({ x: 10185, y: 13797 })
