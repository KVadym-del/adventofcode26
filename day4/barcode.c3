module barcode;

faultdef INVALID_COLOR;

const char UNKNOWN = '?';

const usz STACK_LIMIT = 256;

fn usz? min_instructions(String code)
{
	foreach (c : code)
	{
		switch (c)
		{
			case 'r': case 'o': case 'y': case 'g': case 'b': case 'v': case UNKNOWN:
				break;
			default:
				return INVALID_COLOR~;
		}
	}

	usz n = code.len;
	if (n <= 1) return 1;

	char[STACK_LIMIT] stack_buf;
	@pool()
	{
		char[] slots = n <= STACK_LIMIT ? stack_buf[:n] : mem::temp_array(char, (sz)n);
		for (usz p = 1; p < n; p++)
		{
			if (fits_period(code, slots[:p])) return p;
		}
	};
	return n;
}

fn bool fits_period(String code, char[] slots) @private
{
	slots[..] = UNKNOWN;
	usz r = 0;
	foreach (c : code)
	{
		if (c != UNKNOWN)
		{
			char* slot = &slots[r];
			if (*slot == UNKNOWN)
			{
				*slot = c;
			}
			else if (*slot != c)
			{
				return false;
			}
		}
		if (++r == slots.len) r = 0;
	}
	return true;
}

fn usz? total_instructions(String input)
{
	usz total;
	Splitter lines = input.tokenize("\n");
	while (try line = lines.next())
	{
		line = line.trim_right("\r");
		if (!line.len) continue;
		total += min_instructions(line)!;
	}
	return total;
}

fn usz? joined_instructions(String input)
{
	@pool()
	{
		char[] joined = mem::temp_array(char, (sz)input.len);
		usz len;
		foreach (c : input)
		{
			if (c == '\n' || c == '\r') continue;
			joined[len++] = c;
		}
		return min_instructions((String)joined[:len]);
	};
}
