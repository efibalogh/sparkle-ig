// Generated QPL C-core interposer for the Data Privacy QPL switch.
#import <Foundation/Foundation.h>
#import "SPKPrivacy.h"
#import "../../../Shared/Account/SPKAccountManager.h"
#import <mach-o/dyld.h>
#import <mach-o/loader.h>
#import <mach-o/nlist.h>
#include <string.h>

void *spk_privacy_qpl_orig_MCIQPLAddDoubleAnnotation;
extern void spk_privacy_qpl_hook_MCIQPLAddDoubleAnnotation(void);
extern void MCIQPLAddDoubleAnnotation(void);
void *spk_privacy_qpl_orig_MCIQPLAddIntAnnotation;
extern void spk_privacy_qpl_hook_MCIQPLAddIntAnnotation(void);
extern void MCIQPLAddIntAnnotation(void);
void *spk_privacy_qpl_orig_MCIQPLAddMCCErrorAnnotation;
extern void spk_privacy_qpl_hook_MCIQPLAddMCCErrorAnnotation(void);
extern void MCIQPLAddMCCErrorAnnotation(void);
void *spk_privacy_qpl_orig_MCIQPLAddMcfStrAnnotation;
extern void spk_privacy_qpl_hook_MCIQPLAddMcfStrAnnotation(void);
extern void MCIQPLAddMcfStrAnnotation(void);
void *spk_privacy_qpl_orig_MCIQPLAddPoint;
extern void spk_privacy_qpl_hook_MCIQPLAddPoint(void);
extern void MCIQPLAddPoint(void);
void *spk_privacy_qpl_orig_MCIQPLAddPointWithPointAnnotations;
extern void spk_privacy_qpl_hook_MCIQPLAddPointWithPointAnnotations(void);
extern void MCIQPLAddPointWithPointAnnotations(void);
void *spk_privacy_qpl_orig_MCIQPLAddStrAnnotation;
extern void spk_privacy_qpl_hook_MCIQPLAddStrAnnotation(void);
extern void MCIQPLAddStrAnnotation(void);
void *spk_privacy_qpl_orig_MCIQPLCallbackAnnotateSingleInt;
extern void spk_privacy_qpl_hook_MCIQPLCallbackAnnotateSingleInt(void);
extern void MCIQPLCallbackAnnotateSingleInt(void);
void *spk_privacy_qpl_orig_MCIQPLExtensionMarkerStartWithLoggingOptions;
extern void spk_privacy_qpl_hook_MCIQPLExtensionMarkerStartWithLoggingOptions(void);
extern void MCIQPLExtensionMarkerStartWithLoggingOptions(void);
void *spk_privacy_qpl_orig_MCIQPLExtensionSetQPLInfo;
extern void spk_privacy_qpl_hook_MCIQPLExtensionSetQPLInfo(void);
extern void MCIQPLExtensionSetQPLInfo(void);
void *spk_privacy_qpl_orig_MCIQPLExtensionStartQPLInfoPropagation;
extern void spk_privacy_qpl_hook_MCIQPLExtensionStartQPLInfoPropagation(void);
extern void MCIQPLExtensionStartQPLInfoPropagation(void);
void *spk_privacy_qpl_orig_MCIQPLExtensionStopQPLInfoPropagation;
extern void spk_privacy_qpl_hook_MCIQPLExtensionStopQPLInfoPropagation(void);
extern void MCIQPLExtensionStopQPLInfoPropagation(void);
void *spk_privacy_qpl_orig_MCIQPLMarkerAnnotate;
extern void spk_privacy_qpl_hook_MCIQPLMarkerAnnotate(void);
extern void MCIQPLMarkerAnnotate(void);
void *spk_privacy_qpl_orig_MCIQPLMarkerAnnotateBool;
extern void spk_privacy_qpl_hook_MCIQPLMarkerAnnotateBool(void);
extern void MCIQPLMarkerAnnotateBool(void);
void *spk_privacy_qpl_orig_MCIQPLMarkerAnnotateDouble;
extern void spk_privacy_qpl_hook_MCIQPLMarkerAnnotateDouble(void);
extern void MCIQPLMarkerAnnotateDouble(void);
void *spk_privacy_qpl_orig_MCIQPLMarkerAnnotateIntArray;
extern void spk_privacy_qpl_hook_MCIQPLMarkerAnnotateIntArray(void);
extern void MCIQPLMarkerAnnotateIntArray(void);
void *spk_privacy_qpl_orig_MCIQPLMarkerAnnotateSingleInt;
extern void spk_privacy_qpl_hook_MCIQPLMarkerAnnotateSingleInt(void);
extern void MCIQPLMarkerAnnotateSingleInt(void);
void *spk_privacy_qpl_orig_MCIQPLMarkerAnnotateSingleString;
extern void spk_privacy_qpl_hook_MCIQPLMarkerAnnotateSingleString(void);
extern void MCIQPLMarkerAnnotateSingleString(void);
void *spk_privacy_qpl_orig_MCIQPLMarkerDrop;
extern void spk_privacy_qpl_hook_MCIQPLMarkerDrop(void);
extern void MCIQPLMarkerDrop(void);
void *spk_privacy_qpl_orig_MCIQPLMarkerEnd;
extern void spk_privacy_qpl_hook_MCIQPLMarkerEnd(void);
extern void MCIQPLMarkerEnd(void);
void *spk_privacy_qpl_orig_MCIQPLMarkerEndWithTimestamp;
extern void spk_privacy_qpl_hook_MCIQPLMarkerEndWithTimestamp(void);
extern void MCIQPLMarkerEndWithTimestamp(void);
void *spk_privacy_qpl_orig_MCIQPLMarkerIsOn;
extern void spk_privacy_qpl_hook_MCIQPLMarkerIsOn(void);
extern void MCIQPLMarkerIsOn(void);
void *spk_privacy_qpl_orig_MCIQPLMarkerPoint;
extern void spk_privacy_qpl_hook_MCIQPLMarkerPoint(void);
extern void MCIQPLMarkerPoint(void);
void *spk_privacy_qpl_orig_MCIQPLMarkerPointWithAnnotation;
extern void spk_privacy_qpl_hook_MCIQPLMarkerPointWithAnnotation(void);
extern void MCIQPLMarkerPointWithAnnotation(void);
void *spk_privacy_qpl_orig_MCIQPLMarkerPointWithFullAnnotation;
extern void spk_privacy_qpl_hook_MCIQPLMarkerPointWithFullAnnotation(void);
extern void MCIQPLMarkerPointWithFullAnnotation(void);
void *spk_privacy_qpl_orig_MCIQPLMarkerStart;
extern void spk_privacy_qpl_hook_MCIQPLMarkerStart(void);
extern void MCIQPLMarkerStart(void);
void *spk_privacy_qpl_orig_MCIQPLMarkerStartEx;
extern void spk_privacy_qpl_hook_MCIQPLMarkerStartEx(void);
extern void MCIQPLMarkerStartEx(void);
void *spk_privacy_qpl_orig_MCIQPLMarkEvent;
extern void spk_privacy_qpl_hook_MCIQPLMarkEvent(void);
extern void MCIQPLMarkEvent(void);
void *spk_privacy_qpl_orig_MCIQPLMarkEventWithActionId;
extern void spk_privacy_qpl_hook_MCIQPLMarkEventWithActionId(void);
extern void MCIQPLMarkEventWithActionId(void);
void *spk_privacy_qpl_orig_QPLAnnotationBuilderAddBool;
extern void spk_privacy_qpl_hook_QPLAnnotationBuilderAddBool(void);
extern void QPLAnnotationBuilderAddBool(void);
void *spk_privacy_qpl_orig_QPLAnnotationBuilderAddDouble;
extern void spk_privacy_qpl_hook_QPLAnnotationBuilderAddDouble(void);
extern void QPLAnnotationBuilderAddDouble(void);
void *spk_privacy_qpl_orig_QPLAnnotationBuilderAddInt;
extern void spk_privacy_qpl_hook_QPLAnnotationBuilderAddInt(void);
extern void QPLAnnotationBuilderAddInt(void);
void *spk_privacy_qpl_orig_QPLAnnotationBuilderAddString;
extern void spk_privacy_qpl_hook_QPLAnnotationBuilderAddString(void);
extern void QPLAnnotationBuilderAddString(void);
void *spk_privacy_qpl_orig_QPLAnnotationsAddBool;
extern void spk_privacy_qpl_hook_QPLAnnotationsAddBool(void);
extern void QPLAnnotationsAddBool(void);
void *spk_privacy_qpl_orig_QPLAnnotationsAddInt;
extern void spk_privacy_qpl_hook_QPLAnnotationsAddInt(void);
extern void QPLAnnotationsAddInt(void);
void *spk_privacy_qpl_orig_QPLAnnotationsAddString;
extern void spk_privacy_qpl_hook_QPLAnnotationsAddString(void);
extern void QPLAnnotationsAddString(void);
void *spk_privacy_qpl_orig_QPLAnnotationsRelease;
extern void spk_privacy_qpl_hook_QPLAnnotationsRelease(void);
extern void QPLAnnotationsRelease(void);
void *spk_privacy_qpl_orig_QPLEndAllInstancesOfMarker;
extern void spk_privacy_qpl_hook_QPLEndAllInstancesOfMarker(void);
extern void QPLEndAllInstancesOfMarker(void);
void *spk_privacy_qpl_orig_QPLJoinAddAlignmentPoint;
extern void spk_privacy_qpl_hook_QPLJoinAddAlignmentPoint(void);
extern void QPLJoinAddAlignmentPoint(void);
void *spk_privacy_qpl_orig_QPLJoinMarkerStart;
extern void spk_privacy_qpl_hook_QPLJoinMarkerStart(void);
extern void QPLJoinMarkerStart(void);
void *spk_privacy_qpl_orig_QPLJoinMarkerStartOnSession;
extern void spk_privacy_qpl_hook_QPLJoinMarkerStartOnSession(void);
extern void QPLJoinMarkerStartOnSession(void);
void *spk_privacy_qpl_orig_QPLJoinMarkerStartWithOptions;
extern void spk_privacy_qpl_hook_QPLJoinMarkerStartWithOptions(void);
extern void QPLJoinMarkerStartWithOptions(void);
void *spk_privacy_qpl_orig_QPLMarkerAnnotate;
extern void spk_privacy_qpl_hook_QPLMarkerAnnotate(void);
extern void QPLMarkerAnnotate(void);
void *spk_privacy_qpl_orig_QPLMarkerAnnotateDictSync;
extern void spk_privacy_qpl_hook_QPLMarkerAnnotateDictSync(void);
extern void QPLMarkerAnnotateDictSync(void);
void *spk_privacy_qpl_orig_QPLMarkerAnnotateSingleInt;
extern void spk_privacy_qpl_hook_QPLMarkerAnnotateSingleInt(void);
extern void QPLMarkerAnnotateSingleInt(void);
void *spk_privacy_qpl_orig_QPLMarkerAnnotateSingleString;
extern void spk_privacy_qpl_hook_QPLMarkerAnnotateSingleString(void);
extern void QPLMarkerAnnotateSingleString(void);
void *spk_privacy_qpl_orig_QPLMarkerAnnotateSingleStringOnSession;
extern void spk_privacy_qpl_hook_QPLMarkerAnnotateSingleStringOnSession(void);
extern void QPLMarkerAnnotateSingleStringOnSession(void);
void *spk_privacy_qpl_orig_QPLMarkerAnnotateSync;
extern void spk_privacy_qpl_hook_QPLMarkerAnnotateSync(void);
extern void QPLMarkerAnnotateSync(void);
void *spk_privacy_qpl_orig_QPLMarkerAnnotateTypedSync;
extern void spk_privacy_qpl_hook_QPLMarkerAnnotateTypedSync(void);
extern void QPLMarkerAnnotateTypedSync(void);
void *spk_privacy_qpl_orig_QPLMarkerDrop;
extern void spk_privacy_qpl_hook_QPLMarkerDrop(void);
extern void QPLMarkerDrop(void);
void *spk_privacy_qpl_orig_QPLMarkerEnd;
extern void spk_privacy_qpl_hook_QPLMarkerEnd(void);
extern void QPLMarkerEnd(void);
void *spk_privacy_qpl_orig_QPLMarkerEndEx;
extern void spk_privacy_qpl_hook_QPLMarkerEndEx(void);
extern void QPLMarkerEndEx(void);
void *spk_privacy_qpl_orig_QPLMarkerEndOnSession;
extern void spk_privacy_qpl_hook_QPLMarkerEndOnSession(void);
extern void QPLMarkerEndOnSession(void);
void *spk_privacy_qpl_orig_QPLMarkerIsOn;
extern void spk_privacy_qpl_hook_QPLMarkerIsOn(void);
extern void QPLMarkerIsOn(void);
void *spk_privacy_qpl_orig_QPLMarkerPoint;
extern void spk_privacy_qpl_hook_QPLMarkerPoint(void);
extern void QPLMarkerPoint(void);
void *spk_privacy_qpl_orig_QPLMarkerPointEx;
extern void spk_privacy_qpl_hook_QPLMarkerPointEx(void);
extern void QPLMarkerPointEx(void);
void *spk_privacy_qpl_orig_QPLMarkerPointSync;
extern void spk_privacy_qpl_hook_QPLMarkerPointSync(void);
extern void QPLMarkerPointSync(void);
void *spk_privacy_qpl_orig_QPLMarkerStart;
extern void spk_privacy_qpl_hook_QPLMarkerStart(void);
extern void QPLMarkerStart(void);
void *spk_privacy_qpl_orig_QPLMarkerStartEx;
extern void spk_privacy_qpl_hook_QPLMarkerStartEx(void);
extern void QPLMarkerStartEx(void);
void *spk_privacy_qpl_orig_QPLMarkerStartWithSamplingOnSession;
extern void spk_privacy_qpl_hook_QPLMarkerStartWithSamplingOnSession(void);
extern void QPLMarkerStartWithSamplingOnSession(void);
void *spk_privacy_qpl_orig_QPLMarkerTag;
extern void spk_privacy_qpl_hook_QPLMarkerTag(void);
extern void QPLMarkerTag(void);
void *spk_privacy_qpl_orig_QPLMarkEvent;
extern void spk_privacy_qpl_hook_QPLMarkEvent(void);
extern void QPLMarkEvent(void);
void *spk_privacy_qpl_orig_QPLMarkEventDictSync;
extern void spk_privacy_qpl_hook_QPLMarkEventDictSync(void);
extern void QPLMarkEventDictSync(void);
void *spk_privacy_qpl_orig_QPLMarkEventSync;
extern void spk_privacy_qpl_hook_QPLMarkEventSync(void);
extern void QPLMarkEventSync(void);

typedef struct { const void *replacement; const void *replacee; } SPKPrivacyQPLInterposeEntry;
__attribute__((used, section("__DATA,__interpose")))
static const SPKPrivacyQPLInterposeEntry kSPKPrivacyQPLInterpose[] = {
    { (const void *)spk_privacy_qpl_hook_MCIQPLAddDoubleAnnotation, (const void *)MCIQPLAddDoubleAnnotation },
    { (const void *)spk_privacy_qpl_hook_MCIQPLAddIntAnnotation, (const void *)MCIQPLAddIntAnnotation },
    { (const void *)spk_privacy_qpl_hook_MCIQPLAddMCCErrorAnnotation, (const void *)MCIQPLAddMCCErrorAnnotation },
    { (const void *)spk_privacy_qpl_hook_MCIQPLAddMcfStrAnnotation, (const void *)MCIQPLAddMcfStrAnnotation },
    { (const void *)spk_privacy_qpl_hook_MCIQPLAddPoint, (const void *)MCIQPLAddPoint },
    { (const void *)spk_privacy_qpl_hook_MCIQPLAddPointWithPointAnnotations, (const void *)MCIQPLAddPointWithPointAnnotations },
    { (const void *)spk_privacy_qpl_hook_MCIQPLAddStrAnnotation, (const void *)MCIQPLAddStrAnnotation },
    { (const void *)spk_privacy_qpl_hook_MCIQPLCallbackAnnotateSingleInt, (const void *)MCIQPLCallbackAnnotateSingleInt },
    { (const void *)spk_privacy_qpl_hook_MCIQPLExtensionMarkerStartWithLoggingOptions, (const void *)MCIQPLExtensionMarkerStartWithLoggingOptions },
    { (const void *)spk_privacy_qpl_hook_MCIQPLExtensionSetQPLInfo, (const void *)MCIQPLExtensionSetQPLInfo },
    { (const void *)spk_privacy_qpl_hook_MCIQPLExtensionStartQPLInfoPropagation, (const void *)MCIQPLExtensionStartQPLInfoPropagation },
    { (const void *)spk_privacy_qpl_hook_MCIQPLExtensionStopQPLInfoPropagation, (const void *)MCIQPLExtensionStopQPLInfoPropagation },
    { (const void *)spk_privacy_qpl_hook_MCIQPLMarkerAnnotate, (const void *)MCIQPLMarkerAnnotate },
    { (const void *)spk_privacy_qpl_hook_MCIQPLMarkerAnnotateBool, (const void *)MCIQPLMarkerAnnotateBool },
    { (const void *)spk_privacy_qpl_hook_MCIQPLMarkerAnnotateDouble, (const void *)MCIQPLMarkerAnnotateDouble },
    { (const void *)spk_privacy_qpl_hook_MCIQPLMarkerAnnotateIntArray, (const void *)MCIQPLMarkerAnnotateIntArray },
    { (const void *)spk_privacy_qpl_hook_MCIQPLMarkerAnnotateSingleInt, (const void *)MCIQPLMarkerAnnotateSingleInt },
    { (const void *)spk_privacy_qpl_hook_MCIQPLMarkerAnnotateSingleString, (const void *)MCIQPLMarkerAnnotateSingleString },
    { (const void *)spk_privacy_qpl_hook_MCIQPLMarkerDrop, (const void *)MCIQPLMarkerDrop },
    { (const void *)spk_privacy_qpl_hook_MCIQPLMarkerEnd, (const void *)MCIQPLMarkerEnd },
    { (const void *)spk_privacy_qpl_hook_MCIQPLMarkerEndWithTimestamp, (const void *)MCIQPLMarkerEndWithTimestamp },
    { (const void *)spk_privacy_qpl_hook_MCIQPLMarkerIsOn, (const void *)MCIQPLMarkerIsOn },
    { (const void *)spk_privacy_qpl_hook_MCIQPLMarkerPoint, (const void *)MCIQPLMarkerPoint },
    { (const void *)spk_privacy_qpl_hook_MCIQPLMarkerPointWithAnnotation, (const void *)MCIQPLMarkerPointWithAnnotation },
    { (const void *)spk_privacy_qpl_hook_MCIQPLMarkerPointWithFullAnnotation, (const void *)MCIQPLMarkerPointWithFullAnnotation },
    { (const void *)spk_privacy_qpl_hook_MCIQPLMarkerStart, (const void *)MCIQPLMarkerStart },
    { (const void *)spk_privacy_qpl_hook_MCIQPLMarkerStartEx, (const void *)MCIQPLMarkerStartEx },
    { (const void *)spk_privacy_qpl_hook_MCIQPLMarkEvent, (const void *)MCIQPLMarkEvent },
    { (const void *)spk_privacy_qpl_hook_MCIQPLMarkEventWithActionId, (const void *)MCIQPLMarkEventWithActionId },
    { (const void *)spk_privacy_qpl_hook_QPLAnnotationBuilderAddBool, (const void *)QPLAnnotationBuilderAddBool },
    { (const void *)spk_privacy_qpl_hook_QPLAnnotationBuilderAddDouble, (const void *)QPLAnnotationBuilderAddDouble },
    { (const void *)spk_privacy_qpl_hook_QPLAnnotationBuilderAddInt, (const void *)QPLAnnotationBuilderAddInt },
    { (const void *)spk_privacy_qpl_hook_QPLAnnotationBuilderAddString, (const void *)QPLAnnotationBuilderAddString },
    { (const void *)spk_privacy_qpl_hook_QPLAnnotationsAddBool, (const void *)QPLAnnotationsAddBool },
    { (const void *)spk_privacy_qpl_hook_QPLAnnotationsAddInt, (const void *)QPLAnnotationsAddInt },
    { (const void *)spk_privacy_qpl_hook_QPLAnnotationsAddString, (const void *)QPLAnnotationsAddString },
    { (const void *)spk_privacy_qpl_hook_QPLAnnotationsRelease, (const void *)QPLAnnotationsRelease },
    { (const void *)spk_privacy_qpl_hook_QPLEndAllInstancesOfMarker, (const void *)QPLEndAllInstancesOfMarker },
    { (const void *)spk_privacy_qpl_hook_QPLJoinAddAlignmentPoint, (const void *)QPLJoinAddAlignmentPoint },
    { (const void *)spk_privacy_qpl_hook_QPLJoinMarkerStart, (const void *)QPLJoinMarkerStart },
    { (const void *)spk_privacy_qpl_hook_QPLJoinMarkerStartOnSession, (const void *)QPLJoinMarkerStartOnSession },
    { (const void *)spk_privacy_qpl_hook_QPLJoinMarkerStartWithOptions, (const void *)QPLJoinMarkerStartWithOptions },
    { (const void *)spk_privacy_qpl_hook_QPLMarkerAnnotate, (const void *)QPLMarkerAnnotate },
    { (const void *)spk_privacy_qpl_hook_QPLMarkerAnnotateDictSync, (const void *)QPLMarkerAnnotateDictSync },
    { (const void *)spk_privacy_qpl_hook_QPLMarkerAnnotateSingleInt, (const void *)QPLMarkerAnnotateSingleInt },
    { (const void *)spk_privacy_qpl_hook_QPLMarkerAnnotateSingleString, (const void *)QPLMarkerAnnotateSingleString },
    { (const void *)spk_privacy_qpl_hook_QPLMarkerAnnotateSingleStringOnSession, (const void *)QPLMarkerAnnotateSingleStringOnSession },
    { (const void *)spk_privacy_qpl_hook_QPLMarkerAnnotateSync, (const void *)QPLMarkerAnnotateSync },
    { (const void *)spk_privacy_qpl_hook_QPLMarkerAnnotateTypedSync, (const void *)QPLMarkerAnnotateTypedSync },
    { (const void *)spk_privacy_qpl_hook_QPLMarkerDrop, (const void *)QPLMarkerDrop },
    { (const void *)spk_privacy_qpl_hook_QPLMarkerEnd, (const void *)QPLMarkerEnd },
    { (const void *)spk_privacy_qpl_hook_QPLMarkerEndEx, (const void *)QPLMarkerEndEx },
    { (const void *)spk_privacy_qpl_hook_QPLMarkerEndOnSession, (const void *)QPLMarkerEndOnSession },
    { (const void *)spk_privacy_qpl_hook_QPLMarkerIsOn, (const void *)QPLMarkerIsOn },
    { (const void *)spk_privacy_qpl_hook_QPLMarkerPoint, (const void *)QPLMarkerPoint },
    { (const void *)spk_privacy_qpl_hook_QPLMarkerPointEx, (const void *)QPLMarkerPointEx },
    { (const void *)spk_privacy_qpl_hook_QPLMarkerPointSync, (const void *)QPLMarkerPointSync },
    { (const void *)spk_privacy_qpl_hook_QPLMarkerStart, (const void *)QPLMarkerStart },
    { (const void *)spk_privacy_qpl_hook_QPLMarkerStartEx, (const void *)QPLMarkerStartEx },
    { (const void *)spk_privacy_qpl_hook_QPLMarkerStartWithSamplingOnSession, (const void *)QPLMarkerStartWithSamplingOnSession },
    { (const void *)spk_privacy_qpl_hook_QPLMarkerTag, (const void *)QPLMarkerTag },
    { (const void *)spk_privacy_qpl_hook_QPLMarkEvent, (const void *)QPLMarkEvent },
    { (const void *)spk_privacy_qpl_hook_QPLMarkEventDictSync, (const void *)QPLMarkEventDictSync },
    { (const void *)spk_privacy_qpl_hook_QPLMarkEventSync, (const void *)QPLMarkEventSync },
};

typedef struct { const char *name; void **slot; const void *hook; } SPKPrivacyQPLOrigSpec;
static const SPKPrivacyQPLOrigSpec kSPKPrivacyQPLOrigSpecs[] = {
    { "MCIQPLAddDoubleAnnotation", &spk_privacy_qpl_orig_MCIQPLAddDoubleAnnotation, (const void *)spk_privacy_qpl_hook_MCIQPLAddDoubleAnnotation },
    { "MCIQPLAddIntAnnotation", &spk_privacy_qpl_orig_MCIQPLAddIntAnnotation, (const void *)spk_privacy_qpl_hook_MCIQPLAddIntAnnotation },
    { "MCIQPLAddMCCErrorAnnotation", &spk_privacy_qpl_orig_MCIQPLAddMCCErrorAnnotation, (const void *)spk_privacy_qpl_hook_MCIQPLAddMCCErrorAnnotation },
    { "MCIQPLAddMcfStrAnnotation", &spk_privacy_qpl_orig_MCIQPLAddMcfStrAnnotation, (const void *)spk_privacy_qpl_hook_MCIQPLAddMcfStrAnnotation },
    { "MCIQPLAddPoint", &spk_privacy_qpl_orig_MCIQPLAddPoint, (const void *)spk_privacy_qpl_hook_MCIQPLAddPoint },
    { "MCIQPLAddPointWithPointAnnotations", &spk_privacy_qpl_orig_MCIQPLAddPointWithPointAnnotations, (const void *)spk_privacy_qpl_hook_MCIQPLAddPointWithPointAnnotations },
    { "MCIQPLAddStrAnnotation", &spk_privacy_qpl_orig_MCIQPLAddStrAnnotation, (const void *)spk_privacy_qpl_hook_MCIQPLAddStrAnnotation },
    { "MCIQPLCallbackAnnotateSingleInt", &spk_privacy_qpl_orig_MCIQPLCallbackAnnotateSingleInt, (const void *)spk_privacy_qpl_hook_MCIQPLCallbackAnnotateSingleInt },
    { "MCIQPLExtensionMarkerStartWithLoggingOptions", &spk_privacy_qpl_orig_MCIQPLExtensionMarkerStartWithLoggingOptions, (const void *)spk_privacy_qpl_hook_MCIQPLExtensionMarkerStartWithLoggingOptions },
    { "MCIQPLExtensionSetQPLInfo", &spk_privacy_qpl_orig_MCIQPLExtensionSetQPLInfo, (const void *)spk_privacy_qpl_hook_MCIQPLExtensionSetQPLInfo },
    { "MCIQPLExtensionStartQPLInfoPropagation", &spk_privacy_qpl_orig_MCIQPLExtensionStartQPLInfoPropagation, (const void *)spk_privacy_qpl_hook_MCIQPLExtensionStartQPLInfoPropagation },
    { "MCIQPLExtensionStopQPLInfoPropagation", &spk_privacy_qpl_orig_MCIQPLExtensionStopQPLInfoPropagation, (const void *)spk_privacy_qpl_hook_MCIQPLExtensionStopQPLInfoPropagation },
    { "MCIQPLMarkerAnnotate", &spk_privacy_qpl_orig_MCIQPLMarkerAnnotate, (const void *)spk_privacy_qpl_hook_MCIQPLMarkerAnnotate },
    { "MCIQPLMarkerAnnotateBool", &spk_privacy_qpl_orig_MCIQPLMarkerAnnotateBool, (const void *)spk_privacy_qpl_hook_MCIQPLMarkerAnnotateBool },
    { "MCIQPLMarkerAnnotateDouble", &spk_privacy_qpl_orig_MCIQPLMarkerAnnotateDouble, (const void *)spk_privacy_qpl_hook_MCIQPLMarkerAnnotateDouble },
    { "MCIQPLMarkerAnnotateIntArray", &spk_privacy_qpl_orig_MCIQPLMarkerAnnotateIntArray, (const void *)spk_privacy_qpl_hook_MCIQPLMarkerAnnotateIntArray },
    { "MCIQPLMarkerAnnotateSingleInt", &spk_privacy_qpl_orig_MCIQPLMarkerAnnotateSingleInt, (const void *)spk_privacy_qpl_hook_MCIQPLMarkerAnnotateSingleInt },
    { "MCIQPLMarkerAnnotateSingleString", &spk_privacy_qpl_orig_MCIQPLMarkerAnnotateSingleString, (const void *)spk_privacy_qpl_hook_MCIQPLMarkerAnnotateSingleString },
    { "MCIQPLMarkerDrop", &spk_privacy_qpl_orig_MCIQPLMarkerDrop, (const void *)spk_privacy_qpl_hook_MCIQPLMarkerDrop },
    { "MCIQPLMarkerEnd", &spk_privacy_qpl_orig_MCIQPLMarkerEnd, (const void *)spk_privacy_qpl_hook_MCIQPLMarkerEnd },
    { "MCIQPLMarkerEndWithTimestamp", &spk_privacy_qpl_orig_MCIQPLMarkerEndWithTimestamp, (const void *)spk_privacy_qpl_hook_MCIQPLMarkerEndWithTimestamp },
    { "MCIQPLMarkerIsOn", &spk_privacy_qpl_orig_MCIQPLMarkerIsOn, (const void *)spk_privacy_qpl_hook_MCIQPLMarkerIsOn },
    { "MCIQPLMarkerPoint", &spk_privacy_qpl_orig_MCIQPLMarkerPoint, (const void *)spk_privacy_qpl_hook_MCIQPLMarkerPoint },
    { "MCIQPLMarkerPointWithAnnotation", &spk_privacy_qpl_orig_MCIQPLMarkerPointWithAnnotation, (const void *)spk_privacy_qpl_hook_MCIQPLMarkerPointWithAnnotation },
    { "MCIQPLMarkerPointWithFullAnnotation", &spk_privacy_qpl_orig_MCIQPLMarkerPointWithFullAnnotation, (const void *)spk_privacy_qpl_hook_MCIQPLMarkerPointWithFullAnnotation },
    { "MCIQPLMarkerStart", &spk_privacy_qpl_orig_MCIQPLMarkerStart, (const void *)spk_privacy_qpl_hook_MCIQPLMarkerStart },
    { "MCIQPLMarkerStartEx", &spk_privacy_qpl_orig_MCIQPLMarkerStartEx, (const void *)spk_privacy_qpl_hook_MCIQPLMarkerStartEx },
    { "MCIQPLMarkEvent", &spk_privacy_qpl_orig_MCIQPLMarkEvent, (const void *)spk_privacy_qpl_hook_MCIQPLMarkEvent },
    { "MCIQPLMarkEventWithActionId", &spk_privacy_qpl_orig_MCIQPLMarkEventWithActionId, (const void *)spk_privacy_qpl_hook_MCIQPLMarkEventWithActionId },
    { "QPLAnnotationBuilderAddBool", &spk_privacy_qpl_orig_QPLAnnotationBuilderAddBool, (const void *)spk_privacy_qpl_hook_QPLAnnotationBuilderAddBool },
    { "QPLAnnotationBuilderAddDouble", &spk_privacy_qpl_orig_QPLAnnotationBuilderAddDouble, (const void *)spk_privacy_qpl_hook_QPLAnnotationBuilderAddDouble },
    { "QPLAnnotationBuilderAddInt", &spk_privacy_qpl_orig_QPLAnnotationBuilderAddInt, (const void *)spk_privacy_qpl_hook_QPLAnnotationBuilderAddInt },
    { "QPLAnnotationBuilderAddString", &spk_privacy_qpl_orig_QPLAnnotationBuilderAddString, (const void *)spk_privacy_qpl_hook_QPLAnnotationBuilderAddString },
    { "QPLAnnotationsAddBool", &spk_privacy_qpl_orig_QPLAnnotationsAddBool, (const void *)spk_privacy_qpl_hook_QPLAnnotationsAddBool },
    { "QPLAnnotationsAddInt", &spk_privacy_qpl_orig_QPLAnnotationsAddInt, (const void *)spk_privacy_qpl_hook_QPLAnnotationsAddInt },
    { "QPLAnnotationsAddString", &spk_privacy_qpl_orig_QPLAnnotationsAddString, (const void *)spk_privacy_qpl_hook_QPLAnnotationsAddString },
    { "QPLAnnotationsRelease", &spk_privacy_qpl_orig_QPLAnnotationsRelease, (const void *)spk_privacy_qpl_hook_QPLAnnotationsRelease },
    { "QPLEndAllInstancesOfMarker", &spk_privacy_qpl_orig_QPLEndAllInstancesOfMarker, (const void *)spk_privacy_qpl_hook_QPLEndAllInstancesOfMarker },
    { "QPLJoinAddAlignmentPoint", &spk_privacy_qpl_orig_QPLJoinAddAlignmentPoint, (const void *)spk_privacy_qpl_hook_QPLJoinAddAlignmentPoint },
    { "QPLJoinMarkerStart", &spk_privacy_qpl_orig_QPLJoinMarkerStart, (const void *)spk_privacy_qpl_hook_QPLJoinMarkerStart },
    { "QPLJoinMarkerStartOnSession", &spk_privacy_qpl_orig_QPLJoinMarkerStartOnSession, (const void *)spk_privacy_qpl_hook_QPLJoinMarkerStartOnSession },
    { "QPLJoinMarkerStartWithOptions", &spk_privacy_qpl_orig_QPLJoinMarkerStartWithOptions, (const void *)spk_privacy_qpl_hook_QPLJoinMarkerStartWithOptions },
    { "QPLMarkerAnnotate", &spk_privacy_qpl_orig_QPLMarkerAnnotate, (const void *)spk_privacy_qpl_hook_QPLMarkerAnnotate },
    { "QPLMarkerAnnotateDictSync", &spk_privacy_qpl_orig_QPLMarkerAnnotateDictSync, (const void *)spk_privacy_qpl_hook_QPLMarkerAnnotateDictSync },
    { "QPLMarkerAnnotateSingleInt", &spk_privacy_qpl_orig_QPLMarkerAnnotateSingleInt, (const void *)spk_privacy_qpl_hook_QPLMarkerAnnotateSingleInt },
    { "QPLMarkerAnnotateSingleString", &spk_privacy_qpl_orig_QPLMarkerAnnotateSingleString, (const void *)spk_privacy_qpl_hook_QPLMarkerAnnotateSingleString },
    { "QPLMarkerAnnotateSingleStringOnSession", &spk_privacy_qpl_orig_QPLMarkerAnnotateSingleStringOnSession, (const void *)spk_privacy_qpl_hook_QPLMarkerAnnotateSingleStringOnSession },
    { "QPLMarkerAnnotateSync", &spk_privacy_qpl_orig_QPLMarkerAnnotateSync, (const void *)spk_privacy_qpl_hook_QPLMarkerAnnotateSync },
    { "QPLMarkerAnnotateTypedSync", &spk_privacy_qpl_orig_QPLMarkerAnnotateTypedSync, (const void *)spk_privacy_qpl_hook_QPLMarkerAnnotateTypedSync },
    { "QPLMarkerDrop", &spk_privacy_qpl_orig_QPLMarkerDrop, (const void *)spk_privacy_qpl_hook_QPLMarkerDrop },
    { "QPLMarkerEnd", &spk_privacy_qpl_orig_QPLMarkerEnd, (const void *)spk_privacy_qpl_hook_QPLMarkerEnd },
    { "QPLMarkerEndEx", &spk_privacy_qpl_orig_QPLMarkerEndEx, (const void *)spk_privacy_qpl_hook_QPLMarkerEndEx },
    { "QPLMarkerEndOnSession", &spk_privacy_qpl_orig_QPLMarkerEndOnSession, (const void *)spk_privacy_qpl_hook_QPLMarkerEndOnSession },
    { "QPLMarkerIsOn", &spk_privacy_qpl_orig_QPLMarkerIsOn, (const void *)spk_privacy_qpl_hook_QPLMarkerIsOn },
    { "QPLMarkerPoint", &spk_privacy_qpl_orig_QPLMarkerPoint, (const void *)spk_privacy_qpl_hook_QPLMarkerPoint },
    { "QPLMarkerPointEx", &spk_privacy_qpl_orig_QPLMarkerPointEx, (const void *)spk_privacy_qpl_hook_QPLMarkerPointEx },
    { "QPLMarkerPointSync", &spk_privacy_qpl_orig_QPLMarkerPointSync, (const void *)spk_privacy_qpl_hook_QPLMarkerPointSync },
    { "QPLMarkerStart", &spk_privacy_qpl_orig_QPLMarkerStart, (const void *)spk_privacy_qpl_hook_QPLMarkerStart },
    { "QPLMarkerStartEx", &spk_privacy_qpl_orig_QPLMarkerStartEx, (const void *)spk_privacy_qpl_hook_QPLMarkerStartEx },
    { "QPLMarkerStartWithSamplingOnSession", &spk_privacy_qpl_orig_QPLMarkerStartWithSamplingOnSession, (const void *)spk_privacy_qpl_hook_QPLMarkerStartWithSamplingOnSession },
    { "QPLMarkerTag", &spk_privacy_qpl_orig_QPLMarkerTag, (const void *)spk_privacy_qpl_hook_QPLMarkerTag },
    { "QPLMarkEvent", &spk_privacy_qpl_orig_QPLMarkEvent, (const void *)spk_privacy_qpl_hook_QPLMarkEvent },
    { "QPLMarkEventDictSync", &spk_privacy_qpl_orig_QPLMarkEventDictSync, (const void *)spk_privacy_qpl_hook_QPLMarkEventDictSync },
    { "QPLMarkEventSync", &spk_privacy_qpl_orig_QPLMarkEventSync, (const void *)spk_privacy_qpl_hook_QPLMarkEventSync },
};

static const struct mach_header_64 *SPKPrivacyQPLFindFBImage(void) {
    for (uint32_t i = 0; i < _dyld_image_count(); i++) {
        const char *name = _dyld_get_image_name(i);
        if (name && strstr(name, "FBSharedFramework.framework/FBSharedFramework")) {
            const struct mach_header *h = _dyld_get_image_header(i);
            if (h && h->magic == MH_MAGIC_64) {
                return (const struct mach_header_64 *)h;
            }
        }
    }
    return NULL;
}

static const uint8_t *SPKPrivacyQPLMappedPtr(const struct mach_header_64 *mh,
                                     uintptr_t text_vmaddr, uint32_t fileoff) {
    const struct load_command *lc = (const void *)(mh + 1);
    for (uint32_t i = 0; i < mh->ncmds; i++) {
        if (lc->cmd == LC_SEGMENT_64) {
            const struct segment_command_64 *seg = (const void *)lc;
            uint64_t end = seg->fileoff + seg->filesize;
            if ((uint64_t)fileoff >= seg->fileoff && (uint64_t)fileoff < end) {
                uintptr_t off = (uintptr_t)fileoff - (uintptr_t)seg->fileoff;
                return (const uint8_t *)mh + (seg->vmaddr - text_vmaddr) + off;
            }
        }
        lc = (const void *)((const uint8_t *)lc + lc->cmdsize);
    }
    return NULL;
}

// Resolve from the loaded FBSharedFramework symbol table so dlsym can never
// return one of our own replacement hooks.
static void *SPKPrivacyQPLLookupSymbol(const struct mach_header_64 *mh, const char *name) {
    if (!mh) return NULL;
    const struct load_command *lc = (const void *)(mh + 1);
    const struct symtab_command *symtab = NULL;
    uintptr_t text_vmaddr = 0;
    for (uint32_t i = 0; i < mh->ncmds; i++) {
        if (lc->cmd == LC_SEGMENT_64) {
            const struct segment_command_64 *seg = (const void *)lc;
            if (strcmp(seg->segname, "__TEXT") == 0) text_vmaddr = (uintptr_t)seg->vmaddr;
        } else if (lc->cmd == LC_SYMTAB) {
            symtab = (const void *)lc;
        }
        lc = (const void *)((const uint8_t *)lc + lc->cmdsize);
    }
    if (!symtab || symtab->nsyms == 0 || symtab->strsize == 0) return NULL;
    const struct nlist_64 *syms = (const void *)SPKPrivacyQPLMappedPtr(mh, text_vmaddr,
                                                               symtab->symoff);
    const char *strs = (const char *)SPKPrivacyQPLMappedPtr(mh, text_vmaddr,
                                                    symtab->stroff);
    if (!syms || !strs) return NULL;
    uintptr_t slide = (uintptr_t)mh - text_vmaddr;
    for (uint32_t i = 0; i < symtab->nsyms; i++) {
        const struct nlist_64 *nl = &syms[i];
        if ((nl->n_type & N_STAB) || (nl->n_type & N_TYPE) != N_SECT) continue;
        if (nl->n_value == 0) continue;
        uint32_t strx = nl->n_un.n_strx;
        if (strx == 0 || strx >= symtab->strsize) continue;
        const char *s = strs + strx;
        if (s[0] == '_' && strcmp(s + 1, name) == 0) {
            return (void *)(nl->n_value + slide);
        }
    }
    return NULL;
}

static void SPKPrivacyQPLResolveOriginals(void) {
    const struct mach_header_64 *fb = SPKPrivacyQPLFindFBImage();
    size_t n = sizeof(kSPKPrivacyQPLOrigSpecs) / sizeof(kSPKPrivacyQPLOrigSpecs[0]);
    for (size_t i = 0; i < n; i++) {
        void *p = SPKPrivacyQPLLookupSymbol(fb, kSPKPrivacyQPLOrigSpecs[i].name);
        if (p == kSPKPrivacyQPLOrigSpecs[i].hook) p = NULL;
        *kSPKPrivacyQPLOrigSpecs[i].slot = p;
    }
}

static id sSPKPrivacyQPLDefaultsObserver __attribute__((unused));
static id sSPKPrivacyQPLAccountObserver __attribute__((unused));

__attribute__((constructor)) static void SPKPrivacyQPLConstructor(void) {
    @autoreleasepool {
        SPKPrivacyRefreshQPLGate();
        SPKPrivacyQPLResolveOriginals();
        sSPKPrivacyQPLDefaultsObserver = [[NSNotificationCenter defaultCenter]
            addObserverForName:NSUserDefaultsDidChangeNotification
                        object:nil
                         queue:nil
                    usingBlock:^(__unused NSNotification *note) {
                        SPKPrivacyRefreshQPLGate();
                    }];
        sSPKPrivacyQPLAccountObserver = [[NSNotificationCenter defaultCenter]
            addObserverForName:SPKAccountDidChangeNotification
                        object:nil
                         queue:nil
                    usingBlock:^(__unused NSNotification *note) {
                        SPKPrivacyRefreshQPLGate();
                    }];
    }
}
