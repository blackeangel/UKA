import sys


def rul(st):
    """Owner, group and mode as typed by the user -> "owner group mode" (digits only).

    "0 0 755" -> "0 0 755", "1000,1000,0644" -> "1000 1000 0644", "00755" -> "0 0 755".
    Owner and group are a single 0 or up to four digits. An empty string is returned when
    there are not enough digits: the caller (a_atr) then says "wrong format".
    """
    data = ''.join(c for c in st if '0' <= c <= '9')
    result = []
    for _ in range(2):
        if not data:
            return ''
        if data[0] != '0':
            result.append(data[:4])
            data = data[4:]
        else:
            result.append(data[0])
            data = data[1:]
    if not data:
        return ''
    result.append(data)
    return ' '.join(result)


if __name__ == '__main__':
    print(rul(sys.argv[1] if len(sys.argv) > 1 else ''))
