app [main!] { pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst" }

import pf.Path
import pf.Stdout

find_instructions : List(U8) -> List(U8)
find_instructions = |barcode| {
	for n in 1..<barcode.len() {
		result = barcode.fold_with_index_until(List.repeat('?', n), |tape, c, i| {
			match tape.get(i % n) ?? crash "out of bounds" {
				'?' => Continue(tape.set(i % n, c) ?? crash "out of bounds")
				t if t == c or c == '?' => Continue(tape)
				_ => Break([])
			}
		})
		if result != [] {
			return result
		}
	}
	barcode
}

part1 : Str -> U64
part1 = |input| input.split_on("\n").map(|line| find_instructions(line.to_utf8()).len()).sum()

part2 : Str -> U64
part2 = |input| find_instructions(input.to_utf8().drop_if(|c| c == '\n')).len()

main! = |_args| {
	input = Path.read_utf8!("input.txt")?
	Stdout.line!("Part 1: ${part1(input).to_str()}")?
	Stdout.line!("Part 2: ${part2(input).to_str()}")?
	Ok({})
}

test = |input, expected| {
	instructions = find_instructions(input.to_utf8())
	instructions.len() == expected
}

expect test("rgbrgbrgbr", 3)
expect test("?rv", 2)
expect test("o??v???y", 5)
expect test("??bg?v??", 4)
expect test("??b?????", 1)
expect test("???", 1)

expect test("rro???g?g?????r???????g???yy?v?o???vb?g???y??v?or????r?o????????r??v?r", 16)
