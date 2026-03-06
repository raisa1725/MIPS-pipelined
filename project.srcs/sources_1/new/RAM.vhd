library ieee;
  use ieee.std_logic_1164.all;
  use ieee.std_logic_arith.all;
  use ieee.std_logic_unsigned.all;

entity ram is
  port (
    clk        : in  std_logic;
    address    : in  std_logic_vector(15 downto 0);
    write_data : in  std_logic_vector(15 downto 0);
    mem_write  : in  std_logic;
    alu_res    : in  std_logic_vector(15 downto 0);
    mem_to_reg : in  std_logic;
    read_data  : out std_logic_vector(15 downto 0);
    write_data_out : out std_logic_vector(15 downto 0)
  );
end entity ram;

architecture behavioral of ram is

type t_ram is array (0 to 255) of std_logic_vector(15 downto 0);
  signal s_ram : t_ram := (others => (others => '0'));
  
signal s_mem_data : std_logic_vector(15 downto 0);

begin

process(clk)
  begin
    if rising_edge(clk) then
      if mem_write = '1' then
        s_ram(conv_integer(address(7 downto 0))) <= write_data;
      end if;
    end if;
  end process;

  s_mem_data <= s_ram(conv_integer(address(7 downto 0)));
  read_data <= s_mem_data;
  write_data_out <= s_mem_data when mem_to_reg = '1' else alu_res;

end architecture behavioral;