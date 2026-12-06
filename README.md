This was a school project that helped me to learn a whole lot about how computers work (from logic gate to registers/ALU to control unit).

I later added three new instructions to the CPU: multiply, divide and modulo.

- `1000` MUL a: A = A × RAM[a] (low 8 bits)
- `1001` DIV a: A = A ÷ RAM[a] (dividing by 0 gives 255)
- `1010` MOD a: A = A mod RAM[a] (mod 0 gives A)
