#import "NativeReminder.h"
#import <dlfcn.h>

// ReminderKit is resolved at runtime because these selectors are private.
@interface NSObject (QreminderReminderKit)
- (id)backingObject;
- (id)remObjectID;
- (id)fetchListWithObjectID:(id)objectID error:(NSError **)error;
- (instancetype)initWithStore:(id)store;
- (id)updateList:(id)list;
- (id)addReminderWithTitle:(NSString *)title toListChangeItem:(id)list;
- (void)setDueDateComponents:(NSDateComponents *)due;
- (instancetype)initWithDateComponents:(NSDateComponents *)due;
- (instancetype)initWithTimeInterval:(NSTimeInterval)interval;
- (id)addAlarmWithTrigger:(id)trigger;
- (id)addRecurrenceRuleWithFrequency:(NSInteger)frequency interval:(NSInteger)interval end:(id)end;
- (instancetype)initWithUnit:(NSInteger)unit count:(NSInteger)count;
- (id)dueDateDeltaAlertContext;
- (id)addDueDateDeltaAlertWithDueDateDelta:(id)delta;
- (id)account;
- (id)capabilities;
- (BOOL)supportsUrgentAlarm;
- (id)urgentAlarmContext;
- (void)setIsUrgentStateEnabledForCurrentUser:(BOOL)enabled;
- (BOOL)saveSynchronouslyWithError:(NSError **)error;
@end

static BOOL fail(NSError **error, NSString *message) {
    if (error && !*error) {
        *error = [NSError errorWithDomain:@"local.qreminder.native-reminder"
                                    code:1 userInfo:@{NSLocalizedDescriptionKey: message}];
    }
    return NO;
}

BOOL QreminderSaveNative(EKCalendar *list, NSString *title, NSDateComponents *due,
                         NSInteger minutesEarly, EKRecurrenceRule *recurrence,
                         BOOL urgent, NSError **error) {
    NSString *unavailable = @"当前系统或列表无法自动保存所选的「提前提醒」或「紧急」设置。";
    static void *framework;
    if (!framework) {
        framework = dlopen("/System/Library/PrivateFrameworks/ReminderKit.framework/ReminderKit",
                           RTLD_NOW | RTLD_LOCAL);
    }
    if (!framework) return fail(error, unavailable);

    @try {
        Class storeClass = NSClassFromString(@"REMStore");
        Class requestClass = NSClassFromString(@"REMSaveRequest");
        if (![list respondsToSelector:@selector(backingObject)] ||
            ![storeClass instancesRespondToSelector:@selector(fetchListWithObjectID:error:)] ||
            ![requestClass instancesRespondToSelector:@selector(initWithStore:)]) {
            return fail(error, unavailable);
        }

        id backing = [list backingObject];
        if (![backing respondsToSelector:@selector(remObjectID)]) return fail(error, unavailable);
        id listID = [backing remObjectID];
        if (!listID) return fail(error, unavailable);

        id nativeStore = [storeClass new];
        id nativeList = [nativeStore fetchListWithObjectID:listID error:error];
        if (!nativeList) return fail(error, unavailable);
        if (urgent && [nativeList respondsToSelector:@selector(account)]) {
            id account = [nativeList account];
            id capabilities = [account respondsToSelector:@selector(capabilities)] ? [account capabilities] : nil;
            if ([capabilities respondsToSelector:@selector(supportsUrgentAlarm)] && ![capabilities supportsUrgentAlarm]) {
                return fail(error, @"当前提醒事项列表不支持「紧急」。");
            }
        }

        id request = [[requestClass alloc] initWithStore:nativeStore];
        if (![request respondsToSelector:@selector(updateList:)] ||
            ![request respondsToSelector:@selector(addReminderWithTitle:toListChangeItem:)] ||
            ![request respondsToSelector:@selector(saveSynchronouslyWithError:)]) {
            return fail(error, unavailable);
        }

        id listChange = [request updateList:nativeList];
        if (!listChange) return fail(error, unavailable);
        id change = [request addReminderWithTitle:title toListChangeItem:listChange];
        if (![change respondsToSelector:@selector(setDueDateComponents:)] ||
            ![change respondsToSelector:@selector(addAlarmWithTrigger:)]) {
            return fail(error, unavailable);
        }

        [change setDueDateComponents:due];
        id alarm;
        if (recurrence) {
            Class triggerClass = NSClassFromString(@"REMAlarmTimeIntervalTrigger");
            if (![triggerClass instancesRespondToSelector:@selector(initWithTimeInterval:)] ||
                ![change respondsToSelector:@selector(addRecurrenceRuleWithFrequency:interval:end:)]) {
                return fail(error, @"当前系统无法同时保存所选设置和「重复」。");
            }
            // ReminderKit uses the same 0–3 values as EventKit for the four basic frequencies.
            if (![change addRecurrenceRuleWithFrequency:recurrence.frequency interval:recurrence.interval end:nil]) {
                return fail(error, @"未能设置「重复」。");
            }
            alarm = [[triggerClass alloc] initWithTimeInterval:0];
        } else {
            Class triggerClass = NSClassFromString(@"REMAlarmDateTrigger");
            if (![triggerClass instancesRespondToSelector:@selector(initWithDateComponents:)]) {
                return fail(error, unavailable);
            }
            alarm = [[triggerClass alloc] initWithDateComponents:due];
        }
        if (!alarm || ![change addAlarmWithTrigger:alarm]) return fail(error, unavailable);

        if (minutesEarly > 0) {
            Class deltaClass = NSClassFromString(@"REMDueDateDeltaInterval");
            id context = [change respondsToSelector:@selector(dueDateDeltaAlertContext)] ? [change dueDateDeltaAlertContext] : nil;
            if (![context respondsToSelector:@selector(addDueDateDeltaAlertWithDueDateDelta:)] ||
                ![deltaClass instancesRespondToSelector:@selector(initWithUnit:count:)]) {
                return fail(error, unavailable);
            }
            enum { minutes = 0, hours = 1 };
            BOOL wholeHours = minutesEarly % 60 == 0;
            id delta = [[deltaClass alloc] initWithUnit:wholeHours ? hours : minutes
                                                count:wholeHours ? -(minutesEarly / 60) : -minutesEarly];
            if (!delta || ![context addDueDateDeltaAlertWithDueDateDelta:delta]) return fail(error, unavailable);
        }
        if (urgent) {
            id context = [change respondsToSelector:@selector(urgentAlarmContext)] ? [change urgentAlarmContext] : nil;
            if (![context respondsToSelector:@selector(setIsUrgentStateEnabledForCurrentUser:)]) {
                return fail(error, @"当前系统不支持「紧急」。");
            }
            [context setIsUrgentStateEnabledForCurrentUser:YES];
        }
        if (![request saveSynchronouslyWithError:error]) {
            return fail(error, @"「提醒事项」未能保存这条提醒。");
        }
        return YES;
    } @catch (NSException *exception) {
        return fail(error, unavailable);
    }
}
