library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity ticket_top is
    generic (
        DEBOUNCE_CYCLES : positive := 1_250_000;
        PWM_BITS        : positive range 2 to 24 := 14
    );
    port (
        sysclk  : in  std_logic;
        btn     : in  std_logic_vector(3 downto 0);
        sw      : in  std_logic_vector(3 downto 0);
        led     : out std_logic_vector(3 downto 0);
        led6_r  : out std_logic;
        led6_g  : out std_logic;
        led6_b  : out std_logic
    );
end entity;

architecture rtl of ticket_top is
    signal btn_pulse    : std_logic_vector(3 downto 0);
    signal reset_active : std_logic;
    signal cancel_active: std_logic;
    signal red_status   : std_logic;
    signal green_status : std_logic;
    signal blue_status  : std_logic;
    signal pwm_count    : unsigned(PWM_BITS - 1 downto 0) := (others => '0');
    signal pwm_on       : std_logic;
begin
    buttons : for index in btn'range generate
        button_filter : entity work.input_filter
            generic map (STABLE_CYCLES => DEBOUNCE_CYCLES)
            port map (
                clk => sysclk, raw_input => btn(index),
                stable => open, rise_pulse => btn_pulse(index)
            );
    end generate;

    cancel_filter : entity work.input_filter
        generic map (STABLE_CYCLES => DEBOUNCE_CYCLES)
        port map (
            clk => sysclk, raw_input => sw(0),
            stable => cancel_active, rise_pulse => open
        );

    reset_filter : entity work.input_filter
        generic map (STABLE_CYCLES => DEBOUNCE_CYCLES)
        port map (
            clk => sysclk, raw_input => sw(3),
            stable => reset_active, rise_pulse => open
        );

    machine : entity work.ticket_machine
        port map (
            clk => sysclk, reset_active => reset_active,
            cancel_active => cancel_active, button_pulse => btn_pulse,
            amount_led => led, refunded => red_status,
            ticket_issued => green_status, insufficient => blue_status
        );

    -- PWM keeps the RGB LED on for a quarter of each period.
    process (sysclk)
    begin
        if rising_edge(sysclk) then
            pwm_count <= pwm_count + 1;
        end if;
    end process;

    pwm_on <= '1' when pwm_count(PWM_BITS - 1 downto PWM_BITS - 2) = "00" else '0';
    led6_r <= red_status and pwm_on;
    led6_g <= green_status and pwm_on;
    led6_b <= blue_status and pwm_on;
end architecture;
