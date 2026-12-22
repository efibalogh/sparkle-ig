.macro QPL_SAVE
    sub sp, sp, #0xD0
    stp x0, x1, [sp]
    stp x2, x3, [sp, #0x10]
    stp x4, x5, [sp, #0x20]
    stp x6, x7, [sp, #0x30]
    stp x8, x30, [sp, #0x40]
    stp q0, q1, [sp, #0x50]
    stp q2, q3, [sp, #0x70]
    stp q4, q5, [sp, #0x90]
    stp q6, q7, [sp, #0xB0]
.endm
.macro QPL_RESTORE
    ldp x0, x1, [sp]
    ldp x2, x3, [sp, #0x10]
    ldp x4, x5, [sp, #0x20]
    ldp x6, x7, [sp, #0x30]
    ldp x8, x30, [sp, #0x40]
    ldp q0, q1, [sp, #0x50]
    ldp q2, q3, [sp, #0x70]
    ldp q4, q5, [sp, #0x90]
    ldp q6, q7, [sp, #0xB0]
    add sp, sp, #0xD0
.endm
.macro QPL_HOOK sym, idx
    .p2align 2
    .globl _spk_privacy_qpl_hook_\sym
_spk_privacy_qpl_hook_\sym:
    QPL_SAVE
    mov w0, #\idx
    bl _spk_privacy_qpl_gate
    cbz w0, 1f
    mov w0, #0
    ldp x8, x30, [sp, #0x40]
    add sp, sp, #0xD0
    ret
1:
    QPL_RESTORE
    adrp x16, _spk_privacy_qpl_orig_\sym@PAGE
    ldr x16, [x16, _spk_privacy_qpl_orig_\sym@PAGEOFF]
    cbz x16, 2f
    br x16
2:
    mov w0, #0
    ret
.endm

    .text
    QPL_HOOK MCIQPLAddDoubleAnnotation, 0
    QPL_HOOK MCIQPLAddIntAnnotation, 1
    QPL_HOOK MCIQPLAddMCCErrorAnnotation, 2
    QPL_HOOK MCIQPLAddMcfStrAnnotation, 3
    QPL_HOOK MCIQPLAddPoint, 4
    QPL_HOOK MCIQPLAddPointWithPointAnnotations, 5
    QPL_HOOK MCIQPLAddStrAnnotation, 6
    QPL_HOOK MCIQPLCallbackAnnotateSingleInt, 7
    QPL_HOOK MCIQPLExtensionMarkerStartWithLoggingOptions, 8
    QPL_HOOK MCIQPLExtensionSetQPLInfo, 9
    QPL_HOOK MCIQPLExtensionStartQPLInfoPropagation, 10
    QPL_HOOK MCIQPLExtensionStopQPLInfoPropagation, 11
    QPL_HOOK MCIQPLMarkerAnnotate, 12
    QPL_HOOK MCIQPLMarkerAnnotateBool, 13
    QPL_HOOK MCIQPLMarkerAnnotateDouble, 14
    QPL_HOOK MCIQPLMarkerAnnotateIntArray, 15
    QPL_HOOK MCIQPLMarkerAnnotateSingleInt, 16
    QPL_HOOK MCIQPLMarkerAnnotateSingleString, 17
    QPL_HOOK MCIQPLMarkerDrop, 18
    QPL_HOOK MCIQPLMarkerEnd, 19
    QPL_HOOK MCIQPLMarkerEndWithTimestamp, 20
    QPL_HOOK MCIQPLMarkerIsOn, 21
    QPL_HOOK MCIQPLMarkerPoint, 22
    QPL_HOOK MCIQPLMarkerPointWithAnnotation, 23
    QPL_HOOK MCIQPLMarkerPointWithFullAnnotation, 24
    QPL_HOOK MCIQPLMarkerStart, 25
    QPL_HOOK MCIQPLMarkerStartEx, 26
    QPL_HOOK MCIQPLMarkEvent, 27
    QPL_HOOK MCIQPLMarkEventWithActionId, 28
    QPL_HOOK QPLAnnotationBuilderAddBool, 29
    QPL_HOOK QPLAnnotationBuilderAddDouble, 30
    QPL_HOOK QPLAnnotationBuilderAddInt, 31
    QPL_HOOK QPLAnnotationBuilderAddString, 32
    QPL_HOOK QPLAnnotationsAddBool, 33
    QPL_HOOK QPLAnnotationsAddInt, 34
    QPL_HOOK QPLAnnotationsAddString, 35
    QPL_HOOK QPLAnnotationsRelease, 36
    QPL_HOOK QPLEndAllInstancesOfMarker, 37
    QPL_HOOK QPLJoinAddAlignmentPoint, 38
    QPL_HOOK QPLJoinMarkerStart, 39
    QPL_HOOK QPLJoinMarkerStartOnSession, 40
    QPL_HOOK QPLJoinMarkerStartWithOptions, 41
    QPL_HOOK QPLMarkerAnnotate, 42
    QPL_HOOK QPLMarkerAnnotateDictSync, 43
    QPL_HOOK QPLMarkerAnnotateSingleInt, 44
    QPL_HOOK QPLMarkerAnnotateSingleString, 45
    QPL_HOOK QPLMarkerAnnotateSingleStringOnSession, 46
    QPL_HOOK QPLMarkerAnnotateSync, 47
    QPL_HOOK QPLMarkerAnnotateTypedSync, 48
    QPL_HOOK QPLMarkerDrop, 49
    QPL_HOOK QPLMarkerEnd, 50
    QPL_HOOK QPLMarkerEndEx, 51
    QPL_HOOK QPLMarkerEndOnSession, 52
    QPL_HOOK QPLMarkerIsOn, 53
    QPL_HOOK QPLMarkerPoint, 54
    QPL_HOOK QPLMarkerPointEx, 55
    QPL_HOOK QPLMarkerPointSync, 56
    QPL_HOOK QPLMarkerStart, 57
    QPL_HOOK QPLMarkerStartEx, 58
    QPL_HOOK QPLMarkerStartWithSamplingOnSession, 59
    QPL_HOOK QPLMarkerTag, 60
    QPL_HOOK QPLMarkEvent, 61
    QPL_HOOK QPLMarkEventDictSync, 62
    QPL_HOOK QPLMarkEventSync, 63
