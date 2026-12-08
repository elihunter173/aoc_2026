app [main!] { pf: platform "https://github.com/roc-lang/basic-cli/releases/download/0.28.1/7brgwR8YUqfeGrkdfF1V4GPPN7DnP7ftqub9KcrTEZtr.tar.zst" }

import pf.Path
import pf.Stdout

parse = |input| match input.trim() {
	"Seed: ${seed}\nPassword start: ${start}\nPassword length: ${len}" => {
		seed: seed.to_utf8(),
		# Convert start to be 0-indexed
		start: (U64.from_str(start) ?? crash "invalid start: ${start}") - 1,
		len: U64.from_str(len) ?? crash "invalid length: ${len}",
	}
	_ => crash "malformatted input"
}

sqrt = |x| x.to_f64().sqrt().floor_to_u64_try() ?? crash "out of range"

char_at : List(U8), U64 -> U8
char_at = |seed, idx| match seed.get(idx) {
	Ok(c) => c
	Err(OutOfBounds) => {
		# Adjust idx to be relative to the start of the runs
		i = idx - seed.len()
		# The runs start at the triangular numbers: T_n = ( n*(n+1) ) / 2
		# If we solve this for n, we can find our run based on the index
		run = (sqrt(8 * i + 1) - 1) / 2
		# Now reapply the triangular number formula, but with the exact number
		run_start = run * (run + 1) / 2
		# Find index within the run
		run_idx = i - run_start
		reverse_run_idx = run - run_idx
		# I figured out this formula by messing around on graph paper by hand
		next_idx = i + 2 * reverse_run_idx - run_start
		char_at(seed, next_idx)
	}
}

decode = |password| Range.iter(password.start..<(password.start + password.len))
	|> Iter.map(|i| char_at(password.seed, i))
	|> List.from_iter
	|> Str.from_utf8 ?? crash "must be valid utf8"

part1 = |input| input |> parse |> decode

part2 = |input| {
	pass = parse(input)
	decode({ ..pass, start: pass.start + 100000000000000 })
}

main! = |_args| {
	input = Path.read_utf8!("input.txt")?
	Stdout.line!("Part 1: ${Str.inspect(part1(input))}")?
	Stdout.line!("Part 2: ${Str.inspect(part2(input))}")?
	Ok({})
}

expect part1(
	\\Seed: abcde
	\\Password start: 60
	\\Password length: 8
) == "dceacbed"
