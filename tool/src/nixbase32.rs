const ALPHABET: &[u8; 32] = b"0123456789abcdfghijklmnpqrsvwxyz";

pub fn encode(bytes: &[u8]) -> String {
    let len = (bytes.len() * 8 - 1) / 5 + 1;
    (0..len)
        .rev()
        .map(|n| {
            let (i, j) = (n * 5 / 8, n * 5 % 8);
            let mut c = u16::from(bytes[i]) >> j;
            if i + 1 < bytes.len() {
                c |= u16::from(bytes[i + 1]) << (8 - j);
            }
            ALPHABET[usize::from(c & 0x1f)] as char
        })
        .collect()
}
