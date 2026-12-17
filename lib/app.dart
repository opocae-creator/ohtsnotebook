import 'services/notification_service.dart';
import 'services/photo_service.dart';
import 'services/sync_service.dart';
import 'store.dart';

/// 앱 전체에서 함께 쓰는 객체. main()에서 한 번만 만든다.
late final AppStore store;
late final NotificationService notifications;
late final PhotoService photos;
late final SyncService sync;
