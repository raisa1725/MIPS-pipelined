library ieee;
  use ieee.std_logic_1164.all;
  use ieee.std_logic_arith.all;
  use ieee.std_logic_unsigned.all;

entity instr_decode is
  port (
    -- inputs
    clk       : in  std_logic;
    instr     : in  std_logic_vector(15 downto 0);
    wd        : in  std_logic_vector(15 downto 0);
    -- control signal based inputs
    ext_op    : in  std_logic;
    reg_dst   : in  std_logic;
    reg_write : in  std_logic;
    -- outputs
    ext_imm   : out std_logic_vector(15 downto 0);
    func      : out std_logic_vector(2  downto 0);
    rd1       : out std_logic_vector(15 downto 0);
    rd2       : out std_logic_vector(15 downto 0);        
    sa        : out std_logic
  );
end instr_decode;

architecture behavioral of instr_decode is

  component REG_FILE
  port (
    clk : in  std_logic;
    ra1 : in  std_logic_vector(2  downto 0);
    ra2 : in  std_logic_vector(2  downto 0);
    wa  : in  std_logic_vector(2  downto 0);
    wd  : in  std_logic_vector(15 downto 0);
    wen : in  std_logic;
    rd1 : out std_logic_vector(15 downto 0);
    rd2 : out std_logic_vector(15 downto 0)
  );
  end component;
  
  signal mux_out: std_logic_vector(2 downto 0) := (others => '0');
  signal ext_unit: std_logic_vector(15 downto 0) := (others => '0');
  signal s_ra1, s_ra2, s_wa_rt, s_wa_rd, s_wa : std_logic_vector(2 downto 0);
  signal s_imm : std_logic_vector(6 downto 0);

begin

  s_ra1    <= instr(12 downto 10); 
  s_ra2    <= instr(9 downto 7);   
  s_wa_rt  <= instr(9 downto 7);   
  s_wa_rd  <= instr(6 downto 4);  
  s_imm    <= instr(6 downto 0); 
  func     <= instr(2 downto 0);  
  sa       <= instr(3);   

  -- mux
  s_wa <= s_wa_rd when REG_DST = '1' else s_wa_rt;

  regfile_inst : reg_file
  port map (
    clk => clk,
    ra1 => s_ra1,
    ra2 => s_ra2,
    wa  => s_wa,
    wd  => wd,
    wen => reg_write,
    rd1 => rd1,
    rd2 => rd2 
  );

  process(ext_op, s_imm)
  begin
    if ext_op = '1' then
      ext_imm <= (15 downto 7 => s_imm(6)) & s_imm;   -- sign-extend 7-bit immediate
    else
      ext_imm <= (15 downto 7 => '0') & s_imm;        -- zero-extend 7-bit immediate
    end if;
  end process;

end behavioral;