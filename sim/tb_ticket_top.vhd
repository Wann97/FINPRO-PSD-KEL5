library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_ticket_top is
end entity;

architecture test of tb_ticket_top is
    constant CLK_PERIOD : time := 8 ns;
    signal clk  : std_logic := '0';
    signal done : boolean := false;
    signal btn  : std_logic_vector(3 downto 0) := (others => '0');
    signal sw   : std_logic_vector(3 downto 0) := (others => '0');
    signal led  : std_logic_vector(3 downto 0);
    signal rgb  : std_logic_vector(2 downto 0); -- red, green, blue
begin
    clk <= not clk after CLK_PERIOD / 2 when not done else '0';

    dut : entity work.ticket_top
        generic map (DEBOUNCE_CYCLES => 4, PWM_BITS => 4)
        port map (
            sysclk => clk, btn => btn, sw => sw, led => led,
            led6_r => rgb(2), led6_g => rgb(1), led6_b => rgb(0)
        );

    process
        procedure settle is
        begin
            wait for 12 * CLK_PERIOD;
        end procedure;

        procedure press(constant index : natural) is
        begin
            btn(index) <= '1';
            settle;
            btn(index) <= '0';
            settle;
        end procedure;

        procedure check(
            constant label_text : string;
            constant amount     : natural;
            constant color      : std_logic_vector(2 downto 0)
        ) is
            variable on_samples : natural := 0;
        begin
            -- Observe one whole PWM cycle, not just a single instant.
            for sample in 1 to 16 loop
                wait for CLK_PERIOD;
                assert led = std_logic_vector(to_unsigned(amount, led'length))
                    report label_text & ": wrong amount" severity failure;
                assert rgb = "000" or rgb = color
                    report label_text & ": wrong color" severity failure;
                if rgb /= "000" then
                    on_samples := on_samples + 1;
                end if;
            end loop;

            if color = "000" then
                assert on_samples = 0 report label_text & ": RGB should be off"
                    severity failure;
            else
                assert on_samples = 4 report label_text & ": expected 25% RGB duty cycle"
                    severity failure;
            end if;

            report "PASS: " & label_text severity note;
        end procedure;
    begin
        settle;
        check("startup", 0, "000");

        btn(0) <= '1';
        wait for CLK_PERIOD; -- too short to count as a valid press
        btn(0) <= '0';
        settle;
        check("short pulse ignored", 0, "000");

        btn(2) <= '1';
        settle;
        check("held coin counted once", 5, "000");
        btn(2) <= '0';
        settle;

        press(3);
        check("insufficient funds, credit stays", 5, "001");
        press(0);
        check("add missing credit", 6, "000");
        press(3);
        check("exact payment", 0, "010");
        press(2);
        check("result stays until acknowledged", 0, "010");
        press(3);
        check("next customer", 0, "000");

        press(2);
        press(1);
        check("credit above price", 7, "000");
        press(1);
        check("extra coin ignored after credit is enough", 7, "000");
        press(3);
        check("overpayment returns change", 1, "010");
        press(3);

        press(2);
        press(2);
        check("maximum reachable credit", 10, "000");
        press(3);
        check("maximum change", 4, "010");
        press(3);

        press(1);
        sw(0) <= '1';
        settle;
        check("cancel refunds full credit", 2, "100");
        press(3);
        check("switch on keeps refund visible", 2, "100");
        sw(0) <= '0';
        settle;
        press(3);
        check("ready after refund", 0, "000");

        press(2);
        sw(3) <= '1';
        settle;
        press(0);
        check("reset clears amount and blocks coins", 0, "000");
        sw(3) <= '0';
        settle;
        press(0);
        check("accept coins after reset", 1, "000");

        report "ALL TESTS PASSED" severity note;
        done <= true;
        wait;
    end process;
end architecture;
