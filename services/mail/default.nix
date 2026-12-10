{ ... }:
{
  imports = [
    ./bulwark.nix
    # Replaced by Bulwark, which now serves mail.unkn.in. Kept for rollback;
    # its data is still in /var/lib/snappymail. Delete both once Bulwark has
    # proven itself.
    # ./cypht.nix
    # ./snappymail.nix
    ./stalwart.nix
  ];
}
