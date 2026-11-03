// Translate only sidebar view labels. Never modify items, category keys or SQL.
#import <AppKit/AppKit.h>
#import <objc/runtime.h>
static IMP originalView;
static id localizedView(id self, SEL sel, NSOutlineView *outline, NSTableColumn *column, id item) {
    id view = ((id(*)(id,SEL,id,id,id))originalView)(self,sel,outline,column,item);
    if ([view isKindOfClass:NSTableCellView.class]) {
        NSTextField *label = [(NSTableCellView *)view textField];
        static NSDictionary *translations;
        static dispatch_once_t once;
        dispatch_once(&once, ^{ translations = @{@"Video":@"视频", @"Audio":@"音频", @"Compressed":@"压缩文件", @"Document":@"文档", @"Misc":@"杂项"}; });
        NSString *translated = translations[label.stringValue];
        // Skip bound controls: writing their value could update the model.
        if (translated && ![label infoForBinding:NSValueBinding]) label.stringValue = translated;
    }
    return view;
}
__attribute__((constructor)) static void install(void) {
    @autoreleasepool {
        Class cls = NSClassFromString(@"AppDelegate");
        SEL sel = @selector(outlineView:viewForTableColumn:item:);
        Method method = class_getInstanceMethod(cls, sel);
        if (method) { originalView = method_getImplementation(method); method_setImplementation(method, (IMP)localizedView); }
    }
}
