library ieee;
use ieee.std_logic_1164.all;
use ieee.std_logic_arith.all;
use ieee.std_logic_unsigned.all;

entity test_env is
  port (
    clk : in std_logic;
    btn : in std_logic_vector(4 downto 0);
    sw  : in std_logic_vector(15 downto 0);
    led : out std_logic_vector(15 downto 0);
    an  : out std_logic_vector(7 downto 0);
    cat : out std_logic_vector(6 downto 0)
  );
end entity test_env;

architecture behavioral of test_env is

  -- mono-pulse
  signal en, res : std_logic := '0';
  signal s_mpg_out : std_logic_vector(4 downto 0);

  -- display
  signal s_digits_upper, s_digits_lower : std_logic_vector(15 downto 0);
  signal s_digits : std_logic_vector(31 downto 0);

  -- IF stage
  signal s_if_out_instruction, s_if_out_pc_plus_one : std_logic_vector(15 downto 0);
  signal jumpTargetAddress : std_logic_vector(15 downto 0);

  -- IF/ID pipeline
  signal instr_IF_ID, pc_IF_ID : std_logic_vector(15 downto 0);

  -- ID stage
  signal s_id_in_wd, s_id_out_ext_imm, s_id_out_rd1, s_id_out_rd2 : std_logic_vector(15 downto 0);
  signal s_id_out_func : std_logic_vector(2 downto 0);
  signal s_id_out_sa : std_logic;
  signal s_id_in_reg_write : std_logic;

  -- control
  signal s_ctrl_ext_op, s_ctrl_reg_dst, s_ctrl_alu_src, s_ctrl_branch, s_ctrl_jump, s_ctrl_mem_write, s_ctrl_mem_to_reg, s_ctrl_reg_write : std_logic;
  signal s_ctrl_alu_op : std_logic_vector(2 downto 0);

  -- ID/EX pipeline
  signal rd1_ID_EX, rd2_ID_EX, imm_ID_EX : std_logic_vector(15 downto 0);
  signal ctrl_ID_EX : std_logic_vector(8 downto 0);

  -- EX stage
  signal s_eu_out_alu_res, s_eu_out_bta : std_logic_vector(15 downto 0);
  signal s_eu_out_zero : std_logic;

  -- EX/MEM pipeline
  signal aluRes_EX_MEM, rd2_EX_MEM : std_logic_vector(15 downto 0);
  signal ctrl_EX_MEM : std_logic_vector(2 downto 0);

  -- MEM stage
  signal s_mu_out_mem_data, s_mu_out_alu_res : std_logic_vector(15 downto 0);
  signal s_mu_in_mem_write : std_logic := '0';

  -- MEM/WB pipeline
  signal memData_MEM_WB, aluRes_MEM_WB : std_logic_vector(15 downto 0);
  signal ctrl_MEM_WB : std_logic_vector(1 downto 0);

  component mono_pulse_gen
    port (
      clk : in std_logic;
      btn : in std_logic_vector(4 downto 0);
      enable : out std_logic_vector(4 downto 0)
    );
  end component;

  component seven_seg_disp
    port (
      clk : in std_logic;
      digits : in std_logic_vector(31 downto 0);
      an : out std_logic_vector(7 downto 0);
      cat : out std_logic_vector(6 downto 0)
    );
  end component;

  component inst_fetch
    port (
      clk : in std_logic;
      pc_en : in std_logic;
      pc_reset : in std_logic;
      jump : in std_logic;
      pc_src : in std_logic;
      branch_target_address : in std_logic_vector(15 downto 0);
      jump_address : in std_logic_vector(15 downto 0);
      instruction : out std_logic_vector(15 downto 0);
      pc_plus_one : out std_logic_vector(15 downto 0)
    );
  end component;

  component instr_decode
    port (
      clk : in std_logic;
      instr : in std_logic_vector(15 downto 0);
      wd : in std_logic_vector(15 downto 0);
      ext_op : in std_logic;
      reg_dst : in std_logic;
      reg_write : in std_logic;
      ext_imm : out std_logic_vector(15 downto 0);
      func : out std_logic_vector(2 downto 0);
      rd1 : out std_logic_vector(15 downto 0);
      rd2 : out std_logic_vector(15 downto 0);
      sa : out std_logic
    );
  end component;

  component control_unit
    port (
      op_code    : in  std_logic_vector(2 downto 0);
      reg_dst    : out std_logic;
      ext_op     : out std_logic;
      alu_src    : out std_logic;
      branch     : out std_logic;
      jump       : out std_logic;
      alu_op     : out std_logic_vector(2 downto 0);
      mem_write  : out std_logic;
      mem_to_reg : out std_logic;
      reg_write  : out std_logic
    );
  end component;

  component exec_unit
    port (
      ext_imm : in std_logic_vector(15 downto 0);
      func : in std_logic_vector(2 downto 0);
      rd1 : in std_logic_vector(15 downto 0);
      rd2 : in std_logic_vector(15 downto 0);
      pc_plus_one : in std_logic_vector(15 downto 0);
      sa : in std_logic;
      alu_op : in std_logic_vector(2 downto 0);
      alu_src : in std_logic;
      alu_res : out std_logic_vector(15 downto 0);
      bta : out std_logic_vector(15 downto 0);
      zero : out std_logic
    );
  end component;

  component mem_unit
    port (
      clk : in std_logic;
      alu_res_in : in std_logic_vector(15 downto 0);
      rd2 : in std_logic_vector(15 downto 0);
      mem_write : in std_logic;
      mem_data : out std_logic_vector(15 downto 0);
      alu_res_out : out std_logic_vector(15 downto 0)
    );
  end component;

begin

  -- Pulse Gen and Display
  mpg_inst : mono_pulse_gen port map (clk => clk, btn => btn, enable => s_mpg_out);
  en <= s_mpg_out(0); res <= s_mpg_out(2);

  ssd_inst : seven_seg_disp port map (clk => clk, digits => s_digits, an => an, cat => cat);

  jumpTargetAddress <= pc_IF_ID(15 downto 13) & instr_IF_ID(12 downto 0);

  -- IF
  fetch_inst : inst_fetch port map (
    clk => clk,
    pc_en => en,
    pc_reset => res,
    jump => s_ctrl_jump,
    pc_src => s_ctrl_branch and s_eu_out_zero,
    branch_target_address => s_eu_out_bta,
    jump_address => jumpTargetAddress,
    instruction => s_if_out_instruction,
    pc_plus_one => s_if_out_pc_plus_one
  );

  process(clk) begin
    if rising_edge(clk) then
      if res = '1' then
        instr_IF_ID <= (others => '0'); pc_IF_ID <= (others => '0');
      elsif en = '1' then
        instr_IF_ID <= s_if_out_instruction;
        pc_IF_ID <= s_if_out_pc_plus_one;
      end if;
    end if;
  end process;

  -- Control
  control_unit_inst : control_unit port map (
    op_code => instr_IF_ID(15 downto 13),
    reg_dst => s_ctrl_reg_dst,
    ext_op => s_ctrl_ext_op,
    alu_src => s_ctrl_alu_src,
    branch => s_ctrl_branch,
    jump => s_ctrl_jump,
    alu_op => s_ctrl_alu_op,
    mem_write => s_ctrl_mem_write,
    mem_to_reg => s_ctrl_mem_to_reg,
    reg_write => s_ctrl_reg_write
  );

  decode_inst : instr_decode port map (
    clk => clk,
    instr => instr_IF_ID,
    wd => s_id_in_wd,
    ext_op => s_ctrl_ext_op,
    reg_dst => s_ctrl_reg_dst,
    reg_write => s_id_in_reg_write,
    ext_imm => s_id_out_ext_imm,
    func => s_id_out_func,
    rd1 => s_id_out_rd1,
    rd2 => s_id_out_rd2,
    sa => s_id_out_sa
  );

  process(clk) begin
    if rising_edge(clk) then
      if res = '1' then
        rd1_ID_EX <= (others => '0'); rd2_ID_EX <= (others => '0');
        imm_ID_EX <= (others => '0'); ctrl_ID_EX <= (others => '0');
      elsif en = '1' then
        rd1_ID_EX <= s_id_out_rd1;
        rd2_ID_EX <= s_id_out_rd2;
        imm_ID_EX <= s_id_out_ext_imm;
        ctrl_ID_EX <= s_ctrl_reg_write & s_ctrl_mem_to_reg & s_ctrl_mem_write & s_ctrl_jump & s_ctrl_branch & s_ctrl_alu_src & s_ctrl_alu_op;
      end if;
    end if;
  end process;

  exec_unit_inst : exec_unit port map (
    ext_imm => imm_ID_EX,
    func => s_id_out_func,
    rd1 => rd1_ID_EX,
    rd2 => rd2_ID_EX,
    pc_plus_one => pc_IF_ID,
    sa => s_id_out_sa,
    alu_op => ctrl_ID_EX(2 downto 0),
    alu_src => ctrl_ID_EX(3),
    alu_res => s_eu_out_alu_res,
    bta => s_eu_out_bta,
    zero => s_eu_out_zero
  );

  process(clk) begin
    if rising_edge(clk) then
      if res = '1' then
        aluRes_EX_MEM <= (others => '0'); rd2_EX_MEM <= (others => '0'); ctrl_EX_MEM <= (others => '0');
      elsif en = '1' then
        aluRes_EX_MEM <= s_eu_out_alu_res;
        rd2_EX_MEM <= rd2_ID_EX;
        ctrl_EX_MEM <= ctrl_ID_EX(2 downto 0);
      end if;
    end if;
  end process;

  mem_unit_inst : mem_unit port map (
    clk => clk,
    alu_res_in => aluRes_EX_MEM,
    rd2 => rd2_EX_MEM,
    mem_write => ctrl_EX_MEM(2),
    mem_data => s_mu_out_mem_data,
    alu_res_out => s_mu_out_alu_res
  );

  process(clk) begin
    if rising_edge(clk) then
      if res = '1' then
        aluRes_MEM_WB <= (others => '0'); memData_MEM_WB <= (others => '0'); ctrl_MEM_WB <= (others => '0');
      elsif en = '1' then
        aluRes_MEM_WB <= s_mu_out_alu_res;
        memData_MEM_WB <= s_mu_out_mem_data;
        ctrl_MEM_WB <= ctrl_EX_MEM(1 downto 0);
      end if;
    end if;
  end process;

  s_id_in_wd <= memData_MEM_WB when ctrl_MEM_WB(0) = '1' else aluRes_MEM_WB;
  s_id_in_reg_write <= ctrl_MEM_WB(1);
  s_mu_in_mem_write <= s_ctrl_mem_write and en;

  process(sw(11 downto 9)) begin
    case sw(11 downto 9) is
      when "000" => s_digits_upper <= s_if_out_instruction;
      when "001" => s_digits_upper <= s_if_out_pc_plus_one;
      when "010" => s_digits_upper <= s_id_out_rd1;
      when "011" => s_digits_upper <= s_id_out_rd2;
      when "100" => s_digits_upper <= s_id_out_ext_imm;
      when "101" => s_digits_upper <= s_eu_out_alu_res;
      when "110" => s_digits_upper <= s_mu_out_mem_data;
      when "111" => s_digits_upper <= s_id_in_wd;
      when others => s_digits_upper <= (others => '0');
    end case;
  end process;

  process(sw(6 downto 4)) begin
    case sw(6 downto 4) is
      when "000" => s_digits_lower <= s_if_out_instruction;
      when "001" => s_digits_lower <= s_if_out_pc_plus_one;
      when "010" => s_digits_lower <= s_id_out_rd1;
      when "011" => s_digits_lower <= s_id_out_rd2;
      when "100" => s_digits_lower <= s_id_out_ext_imm;
      when "101" => s_digits_lower <= s_eu_out_alu_res;
      when "110" => s_digits_lower <= s_mu_out_mem_data;
      when "111" => s_digits_lower <= s_id_in_wd;
      when others => s_digits_lower <= (others => '0');
    end case;
  end process;

  s_digits <= s_digits_upper & s_digits_lower;

  led <= s_ctrl_alu_op & "00000" & s_ctrl_reg_dst & s_ctrl_ext_op & s_ctrl_alu_src & s_ctrl_branch & s_ctrl_jump & s_ctrl_mem_write & s_ctrl_mem_to_reg & s_ctrl_reg_write;

end behavioral;
