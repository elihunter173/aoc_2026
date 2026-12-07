app [main!] { pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst" }

import pf.Path
import pf.Stdout

Pos : { x : Dec, y : Dec }

add = |a, b| { x: a.x + b.x, y: a.y + b.y }

div = |a, denom| { x: a.x / denom, y: a.y / denom }

Term : [Lit(Pos), Ref(Str)]

Expr : List((Term, Dec))

parse : Str -> Dict(Str, Expr)
parse = |input| {
	num = |n| Dec.from_str(n) ?? crash "malformatted number: ${n}"
	term = |s| match s {
		"${x},${y}" => Lit({ x: num(x), y: num(y) })
		_ => Ref(s)
	}
	input.trim().split_on("\n")
		|> List.map(|line| match line {
			"${a} is at ${pos}" => (a, [(term(pos), 1)])
			"${a} is ${offset} from ${b}" => (a, [(term(offset), 1), (term(b), 1)])
			"${a} is between ${b} and ${c}" => (a, [(term(b), 2), (term(c), 2)])
			_ => crash "malformatted line: ${line}"
		})
		|> Dict.from_list
}

evaluate : Dict(Str, Expr), Str -> Pos
evaluate = |defs, varname| {
	body = defs.get(varname) ?? crash "invalid reference: ${varname}"
	body.fold(
		{ x: 0, y: 0 },
		|acc, (term, denom)| {
			nom = match term {
				Lit(p) => p
				Ref(name) => evaluate(defs, name)
			}
			add(acc, div(nom, denom))
		},
	)
}

part1 = |input| input |> parse |> evaluate("SHOVEL")

part2 = |input| {}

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

expect part1(example) == { x: 10185, y: 13797 }
