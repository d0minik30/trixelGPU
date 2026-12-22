-- Helper functions for calculating sizes.
--
-- They have their own package because a package must not call its own functions
-- in its declarations, and trixel_pkg needs them there.
package util_pkg is
  -- Number of address bits needed for 'depth' memory locations.
  function addr_bits(depth : positive) return positive;
end package;

package body util_pkg is
  function addr_bits(depth : positive) return positive is
    variable bits : positive := 1;
  begin
    while 2 ** bits < depth loop
      bits := bits + 1;
    end loop;
    return bits;
  end function;
end package body;
