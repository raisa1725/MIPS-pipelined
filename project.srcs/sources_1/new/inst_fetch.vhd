library ieee;
  use ieee.std_logic_1164.all;
  use ieee.std_logic_arith.all;
  use ieee.std_logic_unsigned.all;
  
entity inst_fetch is
  port (
    -- inputs
    clk                   : in  std_logic;
    branch_target_address : in  std_logic_vector(15 downto 0);
    jump_address          : in  std_logic_vector(15 downto 0);
    pc_en                 : in  std_logic;
    pc_reset              : in  std_logic;
    -- control signal based inputs
    jump                  : in  std_logic;
    pc_src                : in  std_logic;
    -- outputs
    instruction           : out std_logic_vector(15 downto 0);
    pc_plus_one           : out std_logic_vector(15 downto 0)
  );
end inst_fetch;

architecture behavioral of inst_fetch is

  type t_rom is array (0 to 255) of std_logic_vector(15 downto 0);
  signal s_rom : t_rom := (
  -- R Type
  --  opc rs  rt  rd sa func
    b"000_001_010_011_0_000", -- #x0 x"0530" add  $3 <= $1 + $2 x0b02 + x0c03 = x1705
    b"000_110_100_010_0_001", -- #x1 x"1a21" sub  $2 <= $6 - $4 x123f - x0e05 = x043a
    b"000_000_000_111_1_010", -- #x2 x"007a" sll  $7 <= $0 << 1 x0a01 <<   1  = x1402
    b"000_000_000_111_1_011", -- #x3 x"007b" srl  $7 <= $0 >> 1 x0a01 >>   1  = x0500
    b"000_101_010_110_0_100", -- #x4 x"1564" and  $6 <= $5 & $2 x0f06 & x043a = x0402
    b"000_101_010_110_0_101", -- #x5 x"1565" or   $6 <= $5 | $2 x0f06 | x043a = x0f3e    
  -- I Type  
  --  opc rs  rt  imm
    b"001_111_001_0000101",   -- #x6 x"3c85" addi $1 <= $7 + 5  x0500 + x0005 = x0505
    b"001_111_000_1000001",   -- #x7 x"3c41" addi $4 <= $7 - 63 x0500 - x003f = x04c1
  -- R Type
  --  opc rs  rt  rd sa func
    b"000_001_111_000_0_001", -- #x8 x"0781" sub  $0 <= $1 - $7 x0505 - x0500 = x0005
  -- I Type  
  --  opc rs  rt  imm
    b"011_000_101_0000000",   -- #x9 x"6280" sw   MEM[$0 + 0] <= $5 x0005 + 0 = x0005
    b"010_000_100_0000000",   -- #xa x"4200" lw   $4 <= MEM[$0 + 0] x0005 + 0 = x0005
    b"001_100_000_0000000",   -- #xb x"3000" addi $0 <= $4 + 0 x0005 + 0 = x0005
    b"100_000_100_0000010",   -- #xc x"8202" beq  $4 == $0 x0005 == x0005 PC + 2
    b"100_000_100_0000010",   -- #xd skip
    b"100_000_100_0000010",   -- #xe skip
  -- J Type
  --  opc addr
    b"111_0000000000011",     -- #xf x"e003" j    0003
    others => (others => '1')
  );
  
  signal en: std_logic;
  signal res: std_logic;
  signal pc_out: std_logic_vector(15 downto 0) := (others => '0');
  signal pc_in : std_logic_vector(15 downto 0);
  signal s_mux_jump_out: std_logic_vector(15 downto 0) := (others => '0');
  signal s_mux_branch_out: std_logic_vector(15 downto 0) := (others => '0');
  signal s_adder_out: std_logic_vector(15 downto 0) := (others => '0');
  signal s_digits : std_logic_vector(31 downto 0) := (others => '0');
  signal nextPC : std_logic_vector(15 downto 0);
  signal s_addr: std_logic_vector(7 downto 0);
  signal s_data: std_logic_vector(15 downto 0);

begin

pc_in <= pc_out+1;
s_adder_out <= pc_out + 1;

--ProgramCounter:
process(clk)
begin
if(rising_edge(clk)) then
    if(res='1') then
        pc_out <= x"0000";
    elsif(en='1') then 
        pc_out <= s_mux_jump_out;
    end if;
end if;
end process;

s_adder_out <= 1 + pc_out;

--FirstMUX :
process(clk)
begin
if(pc_src = '1') then
    s_mux_branch_out <= branch_target_address;
else
    s_mux_branch_out <= s_adder_out;
end if;
end process;

--SecondMUX:
process(clk)
begin
if(jump='1') then
    s_mux_jump_out <= jump_address;
else
    s_mux_jump_out <= s_mux_branch_out;
end if;
end process;

s_addr <= pc_out(7 downto 0);
--ROMMemory:

s_data <= s_rom(conv_integer(s_addr(7 downto 0)));


pc_plus_one <= s_adder_out;
instruction <= s_data;

end behavioral;