{ ... }:
{
  imports = [
    # ./pandabot  # nginx site only; the containers run via arion
    ./suggestionbot
  ];
}