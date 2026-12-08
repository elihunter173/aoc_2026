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
	(Sym(s1), Sym(s2)) => order_bytes(s1.to_utf8(), s2.to_utf8())
}

# stdlib doesn't offer string ordering
order_bytes : List(U8), List(U8) -> [Before, Same, After]
order_bytes = |l1, l2| match (l1, l2) {
	([a, .. as r1], [b, .. as r2]) if a == b => order_bytes(r1, r2)
	([a, ..], [b, ..]) => if (a < b) Before else After
	([], []) => Same
	([], _) => Before
	(_, []) => After
}

Expr : List((Dec, Term))

parse : Str -> List(Expr)
parse = |input| {
	term = |s| match s.split_on(",").map(Dec.from_str) {
		[Ok(x), Ok(y)] => Lit({ x, y })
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
	expr.drop_at(idx).map(|(c, t)| (c / -coef, t)) |> Ok
}

normalize : Expr -> Expr
normalize = |expr| expr
	.sort_with(|(_, term1), (_, term2)| order_term(term1, term2))
	.fold([], |norm, next| match (norm.last(), next) {
		(Ok((c1, Sym(s1))), (c2, Sym(s2))) if s1 == s2 => norm.drop_last(1).append((c1 + c2, Sym(s1)))
		(Ok((c1, Lit(v1))), (c2, Lit(v2))) => {
			sum = {
				x: c1 * v1.x + c2 * v2.x,
				y: c1 * v1.y + c2 * v2.y,
			}
			norm.drop_last(1).append((1, Lit(sum)))
		}
		_ => norm.append(next)
	})
	.drop_if(|(coef, _)| coef == 0)

mul : Dec, Expr -> Expr
mul = |scalar, expr| expr.map(|(coef, term)| (scalar * coef, term))

bfs : List(Expr), List({ expr : Expr, seen : List(Str) }) -> Try(Vec2, [NoSolution])
bfs = |defs, queue| match queue.first() {
	Err(_) => Err(NoSolution)
	Ok({ expr, seen }) => match expr {
		[(1, Lit(v))] => Ok(v)
		[(coef, Sym(name)), .. as others] => {
			children = defs
				.keep_oks(|e| pluck_term(e, name))
				.drop_if(|e| seen.any(|n| pluck_term(e, n).is_ok()))
				.map(|e| {
					expr: mul(coef, e).concat(others) |> normalize,
					seen: seen.append(name),
				})
			bfs(defs, queue.drop_at(0).concat(children))
		}
		_ => crash "non-normalized expr: ${Str.inspect(expr)}"
	}
}

evaluate : List(Expr), Expr -> Try(Vec2, [NoSolution])
evaluate = |defs, expr| bfs(defs, [{ expr: normalize(expr), seen: [] }])

part1 = |input| input |> parse |> evaluate([(1, Sym("SHOVEL"))])

part2 = |input| input |> parse |> evaluate([(1, Sym("X"))])

main! = |_args| {
	input = Path.read_utf8!("input.txt")?
	Stdout.line!("Part 1: ${Str.inspect(part1(input))}")?
	Stdout.line!("Part 2: ${Str.inspect(part2(input))}")?
	Ok({})
}

example =
	\\A is at 10606,13707
	\\B is +17,-161 from A
	\\C is -91,+60 from D
	\\E is at 10379,13888
	\\G is +0,-0 from H
	\\SHOVEL is between F and C
	\\F is at 9960,13817
	\\D is between E and B

expect part1(example) == Ok({ x: 10185, y: 13797 })
