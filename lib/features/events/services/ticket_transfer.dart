// Platform-selected ticket transport. On IO platforms the temp-file + gallery
// implementation is used; on web the in-memory share/download implementation.
export 'package:onedistrict/features/events/services/ticket_transfer_web.dart'
    if (dart.library.io) 'ticket_transfer_io.dart';