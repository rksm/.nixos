stock:
if builtins.pathExists ./family.patch then
  stock.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./family.patch ];
  })
else
  stock
