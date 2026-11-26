#import <EventKit/EventKit.h>

NS_ASSUME_NONNULL_BEGIN

BOOL QreminderSaveNative(EKCalendar *list, NSString *title, NSDateComponents *due,
                         NSInteger minutesEarly, EKRecurrenceRule * _Nullable recurrence,
                         BOOL urgent, NSError **error);

NS_ASSUME_NONNULL_END
