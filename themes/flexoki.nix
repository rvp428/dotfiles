let
  base = {
    black = "#100F0F";
    "950" = "#1C1B1A";
    "900" = "#282726";
    "850" = "#343331";
    "800" = "#403E3C";
    "700" = "#575653";
    "600" = "#6F6E69";
    "500" = "#878580";
    "300" = "#B7B5AC";
    "200" = "#CECDC3";
    "150" = "#DAD8CE";
    "100" = "#E6E4D9";
    "50" = "#F2F0E5";
    paper = "#FFFCF0";
  };

  accents = {
    red = {
      "300" = "#E8705F";
      "400" = "#D14D41";
      "600" = "#AF3029";
      "700" = "#942822";
    };
    orange = {
      "400" = "#DA702C";
      "600" = "#BC5215";
      "700" = "#9D4310";
    };
    yellow = {
      "400" = "#D0A215";
      "600" = "#AD8301";
      "700" = "#8E6B01";
    };
    green = {
      "400" = "#879A39";
      "600" = "#66800B";
      "700" = "#536907";
    };
    cyan = {
      "400" = "#3AA99F";
      "600" = "#24837B";
      "700" = "#1C6C66";
    };
    blue = {
      "400" = "#4385BE";
      "600" = "#205EA6";
      "700" = "#1A4F8C";
    };
    purple = {
      "400" = "#8B7EC8";
      "600" = "#5E409D";
      "700" = "#4F3685";
    };
    magenta = {
      "400" = "#CE5D97";
      "600" = "#A02F6F";
      "700" = "#87285E";
    };
  };

  # Semantic roles that intentionally resolve through the terminal's ANSI
  # palette. Tools using these names or indexes follow Ghostty's live
  # light/dark palette swap without needing separate generated variants.
  ansiRoles = {
    foreground = "default";
    background = "default";
    surface = "bright-black";
    muted = "white";
    error = "red";
    success = "green";
    warning = "yellow";
    accent = "blue";
    secondary = "magenta";
    info = "cyan";
  };

  # Canonical indexes for adapters whose configuration accepts ANSI numbers
  # rather than the standard color names above.
  ansiIndices = {
    black = 0;
    red = 1;
    green = 2;
    yellow = 3;
    blue = 4;
    magenta = 5;
    cyan = 6;
    white = 7;
    bright-black = 8;
    bright-red = 9;
    bright-green = 10;
    bright-yellow = 11;
    bright-blue = 12;
    bright-magenta = 13;
    bright-cyan = 14;
    bright-white = 15;
  };

  # Semantic slots in the extended terminal palette. Applications can use
  # these indices without knowing whether Ghostty is currently light or dark.
  extendedAnsiRoles = {
    diffAdded = 16;
    diffAddedEmphasis = 17;
    diffRemoved = 18;
    diffRemovedEmphasis = 19;
    inverseForeground = 20;
    subtleSurface = 21;
    selectionBackground = 22;
  };

  # Editor-facing semantic roles resolve to terminal palette indexes. Most
  # syntax categories can reuse the standard ANSI hues; editor surfaces,
  # selections, and diff fills use the reserved extended slots above. Keeping
  # this map here prevents the Neovim adapter from assigning palette indexes
  # directly while preserving Ghostty-owned light/dark switching.
  editorAnsiRoles = {
    surface = extendedAnsiRoles.subtleSurface;
    selection = extendedAnsiRoles.selectionBackground;
    inverseForeground = extendedAnsiRoles.inverseForeground;
    muted = ansiIndices.white;
    accent = ansiIndices.blue;
    secondary = ansiIndices.magenta;
    info = ansiIndices.cyan;
    error = ansiIndices.red;
    success = ansiIndices.green;
    warning = ansiIndices.yellow;
    keyword = ansiIndices.blue;
    type = ansiIndices.magenta;
    functionName = ansiIndices.green;
    string = ansiIndices.yellow;
    number = ansiIndices.cyan;
    operator = ansiIndices.red;
    punctuation = ansiIndices.white;
    searchBackground = ansiIndices.yellow;
    incrementalSearchBackground = ansiIndices.blue;
    diffAdded = extendedAnsiRoles.diffAdded;
    diffAddedEmphasis = extendedAnsiRoles.diffAddedEmphasis;
    diffRemoved = extendedAnsiRoles.diffRemoved;
    diffRemovedEmphasis = extendedAnsiRoles.diffRemovedEmphasis;
  };

  light = {
    semantic = {
      background = base.paper;
      surface = base."50";
      foreground = base.black;
      muted = base."600";
      accent = accents.blue."600";
      error = accents.red."600";
      success = accents.green."700";
      warning = accents.yellow."700";
      selection = {
        background = base."200";
        foreground = base.black;
      };
      added = accents.green."700";
      removed = accents.red."600";
      diff = {
        addedBackground = "#EEF3DF";
        addedEmphasisBackground = "#E5EDCF";
        removedBackground = "#F8E7E1";
        removedEmphasisBackground = "#F4DAD2";
      };
    };

    cursor = {
      background = accents.blue."600";
      foreground = base.paper;
    };

    # Normal yellow, green, and cyan use the official 700-level colors so the
    # ANSI names used by the shell prompt remain legible in glare.
    ansi = [
      base.black
      accents.red."600"
      accents.green."700"
      accents.yellow."700"
      accents.blue."600"
      accents.magenta."600"
      accents.cyan."700"
      base."600"
      base."300"
      accents.red."400"
      accents.green."600"
      accents.yellow."600"
      accents.blue."400"
      accents.magenta."400"
      accents.cyan."600"
      base."200"
    ];
  };

  dark = {
    semantic = {
      background = base.black;
      surface = base."950";
      foreground = base."200";
      muted = base."500";
      accent = accents.blue."400";
      # Red 300 clears the same 4.5:1 floor as the other normal ANSI colors.
      error = accents.red."300";
      success = accents.green."400";
      warning = accents.yellow."400";
      selection = {
        background = base."800";
        foreground = base."200";
      };
      added = accents.green."400";
      removed = accents.red."300";
      diff = {
        addedBackground = "#20281C";
        addedEmphasisBackground = "#242E1C";
        removedBackground = "#2D201E";
        removedEmphasisBackground = "#38231F";
      };
    };

    cursor = {
      background = accents.blue."400";
      foreground = base.black;
    };

    ansi = [
      base.black
      accents.red."300"
      accents.green."400"
      accents.yellow."400"
      accents.blue."400"
      accents.magenta."400"
      accents.cyan."400"
      base."500"
      base."700"
      accents.red."600"
      accents.green."600"
      accents.yellow."600"
      accents.blue."600"
      accents.magenta."600"
      accents.cyan."600"
      base."200"
    ];
  };
in {
  inherit base accents ansiRoles ansiIndices extendedAnsiRoles editorAnsiRoles;
  variants = {inherit light dark;};
}
