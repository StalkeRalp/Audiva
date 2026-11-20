import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';

enum AudivaGlyph {
  home,
  discover,
  search,
  music,
  add,
  play,
  pause,
  previous,
  next,
  folder,
  favorite,
  settings,
  clock,
  album,
  profile,
  shuffle,
  queue,
  repeat,
  statistics,
  download,
  close,
  more,
  sparkles,
}

class AudivaIcon extends StatelessWidget {
  const AudivaIcon(this.glyph, {super.key, this.size = 22, this.color});
  final AudivaGlyph glyph;
  final double size;
  final Color? color;
  dynamic get _icon => switch (glyph) {
    AudivaGlyph.home => HugeIcons.strokeRoundedHome01,
    AudivaGlyph.discover => HugeIcons.strokeRoundedCompass,
    AudivaGlyph.search => HugeIcons.strokeRoundedSearch01,
    AudivaGlyph.music => HugeIcons.strokeRoundedMusicNote01,
    AudivaGlyph.add => HugeIcons.strokeRoundedAdd01,
    AudivaGlyph.play => HugeIcons.strokeRoundedPlay,
    AudivaGlyph.pause => HugeIcons.strokeRoundedPause,
    AudivaGlyph.previous => HugeIcons.strokeRoundedPrevious,
    AudivaGlyph.next => HugeIcons.strokeRoundedNext,
    AudivaGlyph.folder => HugeIcons.strokeRoundedFolderOpen,
    AudivaGlyph.favorite => HugeIcons.strokeRoundedFavourite,
    AudivaGlyph.settings => HugeIcons.strokeRoundedSettings01,
    AudivaGlyph.clock => HugeIcons.strokeRoundedClock01,
    AudivaGlyph.album => HugeIcons.strokeRoundedAlbum01,
    AudivaGlyph.profile => HugeIcons.strokeRoundedUser,
    AudivaGlyph.shuffle => HugeIcons.strokeRoundedShuffle,
    AudivaGlyph.queue => HugeIcons.strokeRoundedQueue01,
    AudivaGlyph.repeat => HugeIcons.strokeRoundedRepeat,
    AudivaGlyph.statistics => HugeIcons.strokeRoundedChartBarBig,
    AudivaGlyph.download => HugeIcons.strokeRoundedDownload01,
    AudivaGlyph.close => HugeIcons.strokeRoundedCancel01,
    AudivaGlyph.more => HugeIcons.strokeRoundedMoreHorizontal,
    AudivaGlyph.sparkles => HugeIcons.strokeRoundedSparkles,
  };
  @override
  Widget build(BuildContext context) =>
      HugeIcon(icon: _icon, size: size, color: color);
}
