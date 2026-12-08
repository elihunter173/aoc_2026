app [main!] { pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst" }

import pf.Path
import pf.Stdout

parse = |input| match input.trim() {
	"Seed: ${seed}\nPassword start: ${start}\nPassword length: ${len}" => {
		seed: seed.to_utf8(),
		start: U64.from_str(start) ?? crash "invalid start: ${start}",
		len: U64.from_str(len) ?? crash "invalid length: ${len}",
	}
	_ => crash "malformatted input"
}

extend_to_length = |seed, i, len| {
	if seed.len() >= len {
		seed
	} else {
		ext = seed.sublist({ start: i - 1, len: i }).rev()
		extend_to_length(seed.concat(ext), i + 1, len)
	}
}

part1 = |input| {
	password = parse(input)
	extended = extend_to_length(
		password.seed,
		1,
		password.start + password.len,
	)
	extended.sublist({ start: password.start - 1, len: password.len })
		|> Str.from_utf8
		?? crash "must be valid utf8"
}

# part2 = |input| {}

main! = |_args| {
	input = Path.read_utf8!("input.txt")?
	Stdout.line!("Part 1: ${Str.inspect(part1(input))}")?
	# Stdout.line!("Part 2: ${Str.inspect(part2(input))}")?
	Ok({})
}

expect part1(
	\\Seed: abcde
	\\Password start: 60
	\\Password length: 8
) == "dceacbed"
