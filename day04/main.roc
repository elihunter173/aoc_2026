app [main!] { pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst" }

import pf.Path
import pf.Stdout

find_instructions : List(U8) -> List(U8)
find_instructions = |barcode| {
	for instruction_len in 1..=barcode.len() {
		var $instructions = List.repeat('?', instruction_len)
		var $success = True
		for (i, c) in barcode.iter().with_index() {
			idx = i % $instructions.len()
			inst = $instructions.get(idx) ?? crash "invalid index"
			match (inst, c) {
				('?', _) => {
					$instructions = $instructions.set(idx, c) ?? crash "invalid index"
				}
				(_, '?') => {}
				(a, b) => {
					if a != b {
						$success = False
						break
					}
				}
			}
		}
		if $success {
			return $instructions
		}
	}
	crash "unreachable"
}

part1 : Str -> U64
part1 = |input| {
	input.split_on("\n")
		.map(|line| find_instructions(line.to_utf8()).len())
		.sum()
}

part2 : Str -> U64
part2 = |input| {
	cleaned = Str.join_with(input.split_on("\n"), "")
	find_instructions(cleaned.to_utf8()).len()
}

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
