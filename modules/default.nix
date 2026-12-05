# Reusable building blocks: each module here declares its own options
# (`options.services.<name>`) and does nothing until a host enables it.
# Host-specific settings belong in services/, not here.
{
  imports = [
    ./cypht
    ./infernal-ui-docs
    ./pelican-wings
    # ./pterodactyl-wings
  ];
}
