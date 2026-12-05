module microwave;

import std::collections::list, std::collections::set;

faultdef INVALID_BUTTON;

enum Kind
{
	APPEND,    // [A]
	MULTIPLY,  // [*A]
	DIVIDE,    // [/A]
	REPLACE,   // [A->B]
	OCTAL,     // [oct]
	BACKSPACE, // [bksp]
}

struct Button
{
	Kind kind;
	String digits;
	String with;
	ulong operand;
}

fn bool is_digits(String s) @private
{
	if (!s.len) return false;
	foreach (c : s) if (!c.is_digit()) return false;
	return true;
}

fn String normalize(String s) @private
{
	usz i;
	while (i < s.len && s[i] == '0') i++;
	return i == s.len ? "0" : s[i..];
}

fn ulong? parse_operand(String s) @private
{
	if (!is_digits(s)) return INVALID_BUTTON~;
	return s.to_ulong() ?? INVALID_BUTTON~;
}

fn Button? parse_button(String label)
{
	switch
	{
		case label == "oct":
			return { .kind = OCTAL };
		case label == "bksp":
			return { .kind = BACKSPACE };
		case label.starts_with("*"):
			return { .kind = MULTIPLY, .operand = parse_operand(label[1..])! };
		case label.starts_with("/"):
			ulong divisor = parse_operand(label[1..])!;
			if (!divisor) return INVALID_BUTTON~;
			return { .kind = DIVIDE, .operand = divisor };
		case label.contains("->"):
			sz arrow = label.index_of("->")!!;
			String from = label[:arrow];
			String to = label[arrow + 2..];
			if (!is_digits(from) || !is_digits(to)) return INVALID_BUTTON~;
			return { .kind = REPLACE, .digits = from, .with = to };
		case is_digits(label):
			return { .kind = APPEND, .digits = label };
		default:
			return INVALID_BUTTON~;
	}
}

fn Button[]? parse_buttons(String input)
{
	List{Button} buttons;
	buttons.tinit();
	usz i;
	while (i < input.len)
	{
		char c = input[i];
		if (c.is_space())
		{
			i++;
			continue;
		}
		if (c != '[') return INVALID_BUTTON~;
		sz? close = input[i + 1..].index_of("]");
		if (catch close) return INVALID_BUTTON~;
		buttons.push(parse_button(input[i + 1:close])!);
		i += (usz)close + 2;
	}
	return buttons.array_view();
}

fn String multiply(String value, ulong factor) @private
{
	if (value == "0" || !factor) return "0";
	char[] out = mem::temp_array(char, value.len + 20);
	usz pos = out.len;
	uint128 carry;
	foreach_r (c : value)
	{
		carry += (uint128)(c - '0') * factor;
		out[--pos] = (char)('0' + carry % 10);
		carry /= 10;
	}
	for (; carry; carry /= 10) out[--pos] = (char)('0' + carry % 10);
	return (String)out[pos..];
}

fn String divide(String value, ulong divisor) @private
{
	char[] out = mem::temp_array(char, value.len);
	uint128 rem;
	foreach (i, c : value)
	{
		rem = rem * 10 + (uint128)(c - '0');
		out[i] = (char)('0' + rem / divisor);
		rem %= divisor;
	}
	return normalize((String)out);
}

fn String to_octal(String value) @private
{
	if (value == "0") return "0";
	char[] num = mem::temp_array(char, value.len);
	foreach (i, c : value) num[i] = c - '0';
	char[] out = mem::temp_array(char, value.len * 2);
	usz pos = out.len;
	usz start;
	while (start < num.len)
	{
		uint rem;
		for (usz i = start; i < num.len; i++)
		{
			uint cur = rem * 10 + num[i];
			num[i] = (char)(cur / 8);
			rem = cur % 8;
		}
		out[--pos] = (char)('0' + rem);
		while (start < num.len && !num[start]) start++;
	}
	return (String)out[pos..];
}

fn String press(Button button, String value)
{
	switch (button.kind)
	{
		case APPEND:
			return normalize(value.tconcat(button.digits));
		case MULTIPLY:
			return multiply(value, button.operand);
		case DIVIDE:
			return divide(value, button.operand);
		case REPLACE:
			return normalize(value.treplace(button.digits, button.with));
		case OCTAL:
			return to_octal(value);
		case BACKSPACE:
			return value.len <= 1 ? "0" : value[:value.len - 1];
	}
}

const int UNLIMITED = -1;

fn String? reachable_sum(Allocator allocator, String input, int max_presses = 3, sz max_digits = 0) => @pool()
{
	Button[] buttons = parse_buttons(input)!;

	HashSet{String} seen;
	seen.tinit();
	seen.add("0");
	List{String} frontier;
	frontier.tinit();
	frontier.push("0");

	for (int p = 0; (max_presses < 0 || p < max_presses) && frontier.len(); p++)
	{
		List{String} next;
		next.tinit();
		foreach (value : frontier)
		{
			foreach (button : buttons)
			{
				String result = press(button, value);
				if (max_digits && result.len > max_digits) continue;
				if (seen.add(result)) next.push(result);
			}
		}
		frontier = next;
	}

	String[] values = seen.tvalues();
	sz longest = 1;
	foreach (v : values) longest = max(longest, v.len);
	char[] acc = mem::temp_array(char, longest + 20);
	foreach (v : values)
	{
		char carry;
		usz i;
		foreach_r (c : v)
		{
			char d = acc[i] + (c - '0') + carry;
			acc[i++] = d % 10;
			carry = d / 10;
		}
		for (; carry; i++)
		{
			char d = acc[i] + carry;
			acc[i] = d % 10;
			carry = d / 10;
		}
	}
	sz top = acc.len;
	while (top > 1 && !acc[top - 1]) top--;
	char[] out = alloc::alloc_array(allocator, char, top);
	foreach (i, &c : out) *c = '0' + acc[top - 1 - i];
	return (String)out;
}
