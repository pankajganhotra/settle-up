/// Round a money amount to 2 decimals using banker's-style ints to avoid
/// floating-point drift. Use at storage boundaries and display.
double roundMoney(double v) => (v * 100).round() / 100;
