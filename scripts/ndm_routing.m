// NDM 1.4 build 24: choose the output directory in SegmentManager path selection.
// No engine/request writes, SQL rewrites, file moves, or executable memory patches.
#import <AppKit/AppKit.h>
#import <objc/runtime.h>
#import <mach/mach.h>
#import <mach/mach_vm.h>
#import <mach-o/dyld.h>
#include <stdint.h>
#include <string.h>
static IMP oldOutput, oldCategories;
static uintptr_t imageBase;
static _Thread_local BOOL routed;
static _Thread_local char pendingPath[4096];
#if defined(__arm64__)
static const uintptr_t outputReturn=0x247a4, categoriesReturn=0x5f784, finalizeStart=0x237e0;
static const unsigned char fingerprint[16]={0xfc,0x6f,0xba,0xa9,0xfa,0x67,0x01,0xa9,0xf8,0x5f,0x02,0xa9,0xf6,0x57,0x03,0xa9};
#else
static const uintptr_t outputReturn=0x2333d, categoriesReturn=0x22c0c, finalizeStart=0x22192;
static const unsigned char fingerprint[16]={0x55,0x48,0x89,0xe5,0x41,0x57,0x41,0x56,0x41,0x55,0x41,0x54,0x53,0x48,0x81,0xec};
#endif
static BOOL readMemory(uintptr_t address, void *buffer, size_t length) {
    mach_vm_size_t actual=0;
    return address>4096 && mach_vm_read_overwrite(mach_task_self(),address,length,(mach_vm_address_t)buffer,&actual)==KERN_SUCCESS && actual==length;
}
static NSString *segmentFilename(uintptr_t segment) {
    uintptr_t response=segment; unsigned char rep[24];
    if (!readMemory(response+0x50,rep,24)) return nil;
    uintptr_t pointer; uint64_t length;
#if defined(__arm64__)
    if (rep[23]&0x80) { memcpy(&pointer,rep,8); memcpy(&length,rep+8,8); }
    else { length=rep[23]; if(length>4)return nil; pointer=response+0x50; }
#else
    if (rep[0]&1) { memcpy(&pointer,rep+16,8); memcpy(&length,rep+8,8); }
    else { length=rep[0]>>1; if(length>4)return nil; pointer=response+0x50+4; }
#endif
    if (!length || length>1024) return nil;
    uint32_t text[1025];
    if (!readMemory(pointer,text,(length+1)*4) || text[length]!=0) return nil;
    for(uint64_t i=0;i<length;i++) if(text[i]<32 || text[i]>0x10ffff || (text[i]>=0xd800 && text[i]<=0xdfff)) return nil;
    NSString *name=[[NSString alloc] initWithBytes:text length:length*4 encoding:NSUTF32LittleEndianStringEncoding];
    if (!name.length || ![name isEqualToString:name.lastPathComponent] || [name containsString:@"\\"]) return nil;
    return name;
}
static NSDictionary *readRules(void) {
    NSString *path=[NSHomeDirectory() stringByAppendingPathComponent:@"Library/Application Support/com.NeatDownloadManager/folder-rules.json"];
    NSData *data=[NSData dataWithContentsOfFile:path];
    if(!data) data=[NSData dataWithContentsOfFile:[NSBundle.mainBundle pathForResource:@"ndm_folder_rules" ofType:@"json"]];
    id rules=data?[NSJSONSerialization JSONObjectWithData:data options:0 error:NULL]:nil;
    if(![rules isKindOfClass:NSDictionary.class] || ![rules[@"enabled"] isKindOfClass:NSNumber.class] || ![rules[@"folders"] isKindOfClass:NSDictionary.class] || ![rules[@"fallback"] isKindOfClass:NSString.class])return nil;
    if(rules[@"debug"] && ![rules[@"debug"] isKindOfClass:NSNumber.class])return nil;
    for(id folder in rules[@"folders"]) {
        id extensions=rules[@"folders"][folder];
        if(![folder isKindOfClass:NSString.class] || ![extensions isKindOfClass:NSArray.class])return nil;
        for(id ext in extensions)if(![ext isKindOfClass:NSString.class])return nil;
    }
    return rules;
}
static void logRoute(NSDictionary *rules, NSString *message) {
    if (![rules[@"debug"] boolValue]) return;
    NSString *path=[NSHomeDirectory() stringByAppendingPathComponent:@"Library/Logs/NDM-folder-routing.log"];
    NSData *data=[[message stringByAppendingString:@"\n"] dataUsingEncoding:NSUTF8StringEncoding];
    NSFileHandle *file=[NSFileHandle fileHandleForWritingAtPath:path];
    if(file){ @try{[file seekToEndOfFile];[file writeData:data];} @catch(NSException *e){} [file closeFile]; }
    else [data writeToFile:path atomically:YES];
}
static NSString *destinationForName(NSString *name, NSString *base, NSDictionary *rules) {
    if(!name){logRoute(rules,@"Cannot safely read final filename; native routing retained.");return nil;}
    NSString *extension=name.pathExtension.lowercaseString;
    NSDictionary *folders=rules[@"folders"];
    NSString *folder=nil;
    if([folders isKindOfClass:NSDictionary.class]) for(NSString *candidate in [[folders allKeys] sortedArrayUsingSelector:@selector(compare:)]) {
        id extensions=folders[candidate];
        if([extensions isKindOfClass:NSArray.class] && [extensions containsObject:extension]){folder=candidate;break;}
    }
    if(!folder)folder=rules[@"fallback"];
    if(![folder isKindOfClass:NSString.class] || !folder.length || [folder isEqualToString:@"."] || [folder isEqualToString:@".."] || ![folder isEqualToString:folder.lastPathComponent])return nil;
    NSString *root=[rules[@"root"] isKindOfClass:NSString.class]?[rules[@"root"] stringByExpandingTildeInPath]:base;
    if(!root.isAbsolutePath)return nil;
    NSString *destination=[root stringByAppendingPathComponent:folder];
    NSError *error=nil;
    if(![NSFileManager.defaultManager createDirectoryAtPath:destination withIntermediateDirectories:YES attributes:nil error:&error]){logRoute(rules,[NSString stringWithFormat:@"Directory creation failed: %@",error.localizedDescription]);return nil;}
    logRoute(rules,[NSString stringWithFormat:@"%@ -> %@",name,destination]);
    return [destination stringByAppendingString:@"/"];
}
__attribute__((used,noinline)) id NDMRouteImpl(id self, SEL sel, uintptr_t ignored, uintptr_t caller) {
    if(caller==imageBase+outputReturn && routed) {
        routed=NO;
        return [NSString stringWithUTF8String:pendingPath];
    }
    return ((id(*)(id,SEL))oldOutput)(self,sel);
}
__attribute__((used,noinline)) BOOL NDMCategoryImpl(id self,SEL sel,uintptr_t segment,uintptr_t caller) {
    BOOL enabled=((BOOL(*)(id,SEL))oldCategories)(self,sel);
    if(caller!=imageBase+categoriesReturn)return enabled;
    routed=NO;
    if(!enabled)return enabled;
    // Preserve explicitly stored output paths, including existing/resumed tasks.
    uintptr_t engine=0; unsigned char hasFixedPath=1;
    if(!readMemory(segment+0x98,&engine,8) || !readMemory(engine+0x560,&hasFixedPath,1) || hasFixedPath)return enabled;
    NSDictionary *rules=readRules();
    if(![rules[@"enabled"] boolValue])return enabled;
    NSString *base=((id(*)(id,SEL))oldOutput)(self,@selector(getAppOutputPath));
    NSString *destination=destinationForName(segmentFilename(segment),base,rules);
    if(!destination || [destination lengthOfBytesUsingEncoding:NSUTF8StringEncoding]>=sizeof(pendingPath))return enabled;
    strcpy(pendingPath,destination.UTF8String);
    routed=YES;
    // Suppress the native category suffix only for this task; its native path
    // selection immediately consumes pendingPath on this same engine thread.
    return NO;
}
__attribute__((naked)) static id outputEntry(id self,SEL sel) {
#if defined(__arm64__)
    __asm__("mov x2, x19\nmov x3, x30\nb _NDMRouteImpl");
#else
    __asm__("movq %r14, %rdx\nmovq (%rsp), %rcx\njmp _NDMRouteImpl");
#endif
}
__attribute__((naked)) static BOOL categoryEntry(id self,SEL sel) {
#if defined(__arm64__)
    __asm__("mov x2, x19\nmov x3, x30\nb _NDMCategoryImpl");
#else
    __asm__("movq %r15, %rdx\nmovq (%rsp), %rcx\njmp _NDMCategoryImpl");
#endif
}
__attribute__((constructor)) static void install(void) {
    @autoreleasepool {
        imageBase=(uintptr_t)_dyld_get_image_header(0);
        if(memcmp((void *)(imageBase+finalizeStart),fingerprint,16))return;
        Class cls=NSClassFromString(@"NeatNsUtils");
        Method output=class_getClassMethod(cls,@selector(getAppOutputPath));
        Method categories=class_getClassMethod(cls,@selector(getSettingCategoryFolders));
        if(!output || !categories)return;
        oldOutput=method_getImplementation(output);oldCategories=method_getImplementation(categories);
        method_setImplementation(output,(IMP)outputEntry);
        method_setImplementation(categories,(IMP)categoryEntry);
    }
}
