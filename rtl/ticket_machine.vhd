library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity ticket_machine is
    port (
        clk            : in  std_logic;
        reset_active   : in  std_logic;
        cancel_active  : in  std_logic;
        button_pulse   : in  std_logic_vector(3 downto 0);
        amount_led     : out std_logic_vector(3 downto 0);
        refunded       : out std_logic;
        ticket_issued  : out std_logic;
        insufficient   : out std_logic
    );
end entity;

architecture rtl of ticket_machine is
    constant TICKET_PRICE : positive := 6;
    constant MAX_AMOUNT   : positive := TICKET_PRICE - 1 + 5;
    type state_type is (COLLECTING, TICKET_SHOWN, REFUND_SHOWN);

    signal state          : state_type := COLLECTING;
    signal credit         : natural range 0 to MAX_AMOUNT := 0;
    signal result_amount  : natural range 0 to MAX_AMOUNT := 0;
    signal low_credit     : std_logic := '0';
begin
    process (clk)
        variable coin_value : natural range 0 to 5;
    begin
        if rising_edge(clk) then
            if reset_active = '1' then
                state         <= COLLECTING;
                credit        <= 0;
                result_amount <= 0;
                low_credit    <= '0';
            else
                case state is
                    when COLLECTING =>
                        if cancel_active = '1' then
                            result_amount <= credit;
                            credit        <= 0;
                            low_credit    <= '0';
                            state         <= REFUND_SHOWN;
                        elsif button_pulse = "1000" then
                            if credit >= TICKET_PRICE then
                                result_amount <= credit - TICKET_PRICE;
                                credit        <= 0;
                                low_credit    <= '0';
                                state         <= TICKET_SHOWN;
                            else
                                low_credit <= '1';
                            end if;
                        elsif credit < TICKET_PRICE then
                            case button_pulse is
                                when "0001" => coin_value := 1;
                                when "0010" => coin_value := 2;
                                when "0100" => coin_value := 5;
                                when others => coin_value := 0;
                            end case;

                            if coin_value /= 0 then
                                credit     <= credit + coin_value;
                                low_credit <= '0';
                            end if;
                        end if;

                    when TICKET_SHOWN | REFUND_SHOWN =>
                        -- View the result until BUY is pressed again with CANCEL off.
                        if button_pulse = "1000" and cancel_active = '0' then
                            result_amount <= 0;
                            state         <= COLLECTING;
                        end if;
                end case;
            end if;
        end if;
    end process;

    amount_led    <= std_logic_vector(to_unsigned(credit, amount_led'length))
                     when state = COLLECTING else
                     std_logic_vector(to_unsigned(result_amount, amount_led'length));
    refunded      <= '1' when state = REFUND_SHOWN else '0';
    ticket_issued <= '1' when state = TICKET_SHOWN else '0';
    insufficient  <= low_credit;
end architecture;
