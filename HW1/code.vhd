library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
use IEEE.std_logic_unsigned.all;

entity code is
    Port ( i_clk : in std_logic;
           i_rst : in std_logic;
		   i_upLim:in std_logic_vector(3 downto 0);
		   i_downLim:in std_logic_vector(3 downto 0);
           o_cnt : out std_logic_vector(7 downto 0)
		 );
end code;

architecture Behavioral of code is
	signal div_cnt:std_logic_vector(26 downto 0);
	signal cnt_clk:std_logic;
	signal cnt1:std_logic_vector(3 downto 0);
	signal cnt2:std_logic_vector(3 downto 0);
	signal state:std_logic;
	signal nextState:std_logic;
	signal preNextState:std_logic;
begin
	div_clk:process(i_clk, i_rst)
	begin
		if i_rst = '1' then
			div_cnt <= (others => '0');
		elsif i_clk = '1' and i_clk'event then
			div_cnt <= div_cnt + '1';
		end if;
	end process div_clk;
	cnt_clk <= div_cnt(1);
	
	fsm:process(i_clk, i_rst)
	begin
		if i_rst = '1' then
			state <= '0';
		elsif i_clk = '1' and i_clk'event then
			if preNextState = '0' and nextState = '1' then
				state <= not state;
			else
				null;
			end if;
		end if;
	end process fsm;
	
	cnt_process:process(cnt_clk, i_rst)
	begin
		if i_rst = '1' then
			cnt1 <= i_downLim;
			cnt2 <= i_upLim;
		elsif cnt_clk = '1' and cnt_clk'event then
			case state is
				when '0' =>
					if cnt1 >= i_upLim then
						cnt1 <= i_downLim;
					else
						cnt1 <= cnt1 + '1'; 
					end if;
				when '1' =>
					if cnt2 <= i_downLim then
						cnt2 <= i_upLim;
					else
						cnt2 <= cnt2 - '1'; 
					end if;
				when others =>
					cnt1 <= i_downLim;
					cnt2 <= i_upLim;
			end case;
		end if;
	end process cnt_process;
	o_cnt <= cnt2 & cnt1;
	
	ns_process:process(cnt_clk, i_rst)
	begin
		if i_rst ='1' then
			nextState <= '0';
		elsif cnt_clk = '1' and cnt_clk'event then
			case nextState is
				when '0' =>
					if cnt1 >= i_upLim or cnt2 <= i_downLim then
						nextState <= not nextState ;
					else
						null;
					end if;
				when '1' =>
					nextState <= not nextState ;
				when others =>
					nextState <= '0';
			end case;	
		end if;
	end process ns_process;
	
	prens_process:process(i_clk, i_rst)
	begin
		if i_rst ='1' then
			preNextState <= '0';
		elsif i_clk = '1' and i_clk'event then
			preNextState <= nextState;
		end if;
	end process prens_process;
end Behavioral;
