library ieee;
use ieee.std_logic_1164.all;

entity input_filter is
    generic (
        STABLE_CYCLES : positive := 1_250_000  -- 10 ms at 125 MHz
    );
    port (
        clk         : in  std_logic;
        raw_input   : in  std_logic;
        stable      : out std_logic;
        rise_pulse  : out std_logic
    );
end entity;

architecture rtl of input_filter is
    signal sync_first  : std_logic := '0';
    signal sync_second : std_logic := '0';
    signal clean       : std_logic := '0';
    signal previous    : std_logic := '0';
    signal count       : natural range 0 to STABLE_CYCLES - 1 := 0;

    attribute ASYNC_REG : string;
    attribute ASYNC_REG of sync_first, sync_second : signal is "TRUE";
begin
    process (clk)
    begin
        if rising_edge(clk) then
            -- Synchronize the external signal before using it.
            sync_first  <= raw_input;
            sync_second <= sync_first;
            previous    <= clean;

            if sync_second = clean then
                count <= 0;
            elsif count = STABLE_CYCLES - 1 then
                clean <= sync_second;
                count <= 0;
            else
                count <= count + 1;
            end if;
        end if;
    end process;

    stable     <= clean;
    rise_pulse <= clean and not previous;
end architecture;
