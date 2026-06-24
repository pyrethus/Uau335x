
#ifndef WOW_STRUCTS_H
#define WOW_STRUCTS_H

typedef unsigned char uint8;
typedef unsigned short uint16;
typedef unsigned int uint32;
typedef unsigned long long uint64;
typedef unsigned int uintptr32;

typedef char int8;
typedef short int16;
typedef int int32;
typedef int intptr32;

/*
 * Enums and shit
 */
enum ECreatureTypeId_candidate {
    CREATURE_TYPE_ID_NONE_candidate           = 0,
    CREATURE_TYPE_ID_BEAST_candidate          = 1,
    CREATURE_TYPE_ID_DRAGONKIN_candidate      = 2,
    CREATURE_TYPE_ID_DEMON_candidate          = 3,
    CREATURE_TYPE_ID_ELEMENTAL_candidate      = 4,
    CREATURE_TYPE_ID_GIANT_candidate          = 5,
    CREATURE_TYPE_ID_UNDEAD_candidate         = 6,
    CREATURE_TYPE_ID_HUMANOID_candidate       = 7,
    CREATURE_TYPE_ID_CRITTER_candidate        = 8,
    CREATURE_TYPE_ID_MECHANICAL_candidate     = 9,
    CREATURE_TYPE_ID_NOT_SPECIFIED_candidate  = 10,
    CREATURE_TYPE_ID_TOTEM_candidate          = 11,
    CREATURE_TYPE_ID_NON_COMBAT_PET_candidate = 12,
    CREATURE_TYPE_ID_GAS_CLOUD_candidate      = 13
};

/*
 * Basic math / hit result structures
 */

struct C3Vector_candidate {
    float x;                         /* +0x00 */
    float y;                         /* +0x04 */
    float z;                         /* +0x08 */
};

struct HitResult_candidate {
    uint32 guidLow;                  /* +0x00 */
    uint32 guidHigh;                 /* +0x04 */
    float x;                         /* +0x08 */
    float y;                         /* +0x0C */
    float z;                         /* +0x10 */
    float distance;                  /* +0x14 */
};

struct PickResult_candidate {
    uint32 unk00;                    /* +0x00 */
    uint32 unk04;                    /* +0x04 */
    uint32 unk08;                    /* +0x08 */
    float distance;                  /* +0x0C */
    uint32 guidLow;                  /* +0x10 */
    uint32 guidHigh;                 /* +0x14 */
};

/*
 * Click-target context
 */

struct CClickTargetContext_candidate {
    uint8 _pad000[0x2D8];

    uint32 actionKind;               /* +0x2D8 */

    uint8 _pad2DC[0x04];

    HitResult_candidate hitA;        /* +0x2E0 */

    uint32 guidLow_C;                /* +0x2F8 */
    uint32 guidHigh_C;               /* +0x2FC */
    uint32 actionMode_C;             /* +0x300 */

    uint32 guidLow_D;                /* +0x304 */
    uint32 guidHigh_D;               /* +0x308 */
    uint32 actionMode_D;             /* +0x30C */
};

/*
 * World-frame / picking structures
 */

typedef struct CGWorldFramePickNode_candidate CGWorldFramePickNode_candidate;
typedef struct PickableModel_candidate PickableModel_candidate;

struct CGWorldFrame_candidate {
    uint8 _pad000[0x29C];

    int pickListLinkOffset;                          /* +0x29C */
    void *pickListTailOrSentinel;                    /* +0x2A0 */
    CGWorldFramePickNode_candidate *pickNodeListHead;/* +0x2A4 */

    uint8 _pad2A8[0x28];

    uint32 specialGuidLow_2D0;                       /* +0x2D0 */
    uint32 specialGuidHigh_2D4;                      /* +0x2D4 */

    uint8 _pad2D8[0x7B48];

    void *cameraOrViewData_7E20;                     /* +0x7E20 */
};

struct CGWorldFramePickNode_candidate {
    uint32 unk00;                                    /* +0x00 */
    CGWorldFramePickNode_candidate *next;            /* +0x04 */

    PickableModel_candidate *pickModelRoot;          /* +0x08 */
    float hitDistance;                               /* +0x0C */

    uint32 guidLow;                                  /* +0x10 */
    uint32 guidHigh;                                 /* +0x14 */

    void *object;                                    /* +0x18, temp resolved object ptr */
};

struct PickableModel_candidate {
    uint8 _pad000[0x10];

    uint8 pickableFlags10;                           /* +0x10, bit 0 tested */

    uint8 _pad011[0x17];

    void *pickListOwner;                             /* +0x28, owner + 0x114 active list head */

    uint8 _pad02C[0x1C];

    PickableModel_candidate *parent;                 /* +0x48, used when pickUserData == -1 */

    uint8 _pad04C[0x0C];

    PickableModel_candidate *firstChild;             /* +0x58 */

    uint8 _pad05C[0x04];

    PickableModel_candidate *nextSibling;            /* +0x60 */

    uint8 _pad064[0x270];

    uint32 pickMode;                                 /* +0x2D4 */
    PickableModel_candidate **activePickPrevLink;    /* +0x2D8 */
    PickableModel_candidate *activePickNext;         /* +0x2DC */

    void *pickUserData;                              /* +0x2E0, node ptr or (void *)-1 */
    uint32 sortKey;                                  /* +0x2E4 */
};

struct CPickQueryRecord_candidate {
    PickableModel_candidate *model;                  /* +0x00 */
    float limitOrT;                                  /* +0x04 */
    uint32 unk08;                                    /* +0x08 */
    uint32 sortKey;                                  /* +0x0C */
};

/*
 * Client object structures
 */

struct CGObjectData_candidate {
    uint32 guidLow;                                  /* +0x00 */
    uint32 guidHigh;                                 /* +0x04 */
    uint32 objectTypeFlags;                          /* +0x08 */
};

typedef struct CGObject_C_candidate CGObject_C_candidate;
typedef struct CGObjectVTable_candidate CGObjectVTable_candidate;
typedef struct CGObjectData_candidate CGObjectData_candidate;
typedef struct CGObjectMovement_candidate CGObjectMovement_candidate;
typedef struct CGObjectFieldsD0_candidate CGObjectFieldsD0_candidate;

struct CGObjectFieldsD0_candidate {
    uint8 _pad000[0x28];

    uint32 ownerGuidLow;                 /* +0x28, provisional */
    uint32 ownerGuidHigh;                /* +0x2C, provisional */

    uint8 _pad030[0x14];

    uint8 raceId;                     /* +0x44 */
    uint8 classId;                    /* +0x45 */

    uint8 _pad046[0x02];

    int32 healthOrPower;               /* +0x48, tested > 0 in target-mode filter, provisional */

    uint8 _pad04C[0xC8];

    uint32 ownerGuidPresent;          /* +0x114, provisional */

    uint8 _pad118[0x0C];

    uint32 unitFlags124;                 /* +0x124, bit 5 tested */

    uint8 _pad128[0xAB];

    uint8 shapeshiftId;          /* shapeshift Form Id +0x1D3 */
};

struct CreatureTypeRecord_candidate {
    uint8 _pad000[0x10];

    ECreatureTypeId_candidate creatureTypeId;        /* +0x10 */
};

struct CGObjectMovement_candidate {
    uint8 _pad000[0x08];

    uint32 transportGuidLow;                         /* +0x08 */
    uint32 transportGuidHigh;                        /* +0x0C */

    float x;                                         /* +0x10 */
    float y;                                         /* +0x14 */
    float z;                                         /* +0x18 */

    uint8 _pad01C[0x04];

    float facing;                                    /* +0x20 */

    uint8 _pad024[0x04];

    void *transportPositionContext;                  /* +0x28 */
};

struct CGObject_C_candidate {
    CGObjectVTable_candidate *vtable;    /* +0x000 */

    uint32 unk004;                       /* +0x004 */

    CGObjectData_candidate *data;        /* +0x008 */

    uint8 _pad00C[0x0C];                 /* +0x00C */

    uint32 guidHashKey;                  /* +0x018, compared with guidLow in object hash lookup */

    uint8 _pad01C[0x14];                 /* +0x01C */

    uint32 cachedGuidLow;                /* +0x030, object-local GUID low copy */
    uint32 cachedGuidHigh;               /* +0x034, object-local GUID high copy */

    uint8 _pad038[0x84];                 /* +0x038 */

    uint32 objectFlags;                /* +0x0BC, tested with 0x100000 elsewhere */

    uint8 _pad0C0[0x10];                 /* +0x0C0 */

    CGObjectFieldsD0_candidate *unitFields; /* +0x0D0, external object-fields block */

    uint8 _pad0D4[0x04];                 /* +0x0D4 */

    CGObjectMovement_candidate *movement; /* +0x0D8, movement/position block */

    uint8 _pad0DC[0x888];                /* +0x0DC */

    CreatureTypeRecord_candidate *creatureTypeRecord;  /* +0x964, record with creatureTypeId at +0x10 */

    uint8 _pad968[0x8C];                 /* +0x968 */

    bool disableFormCreatureType;   /* +0x9F4, if nonzero shapeshift form creature type is ignored */

    uint8 _pad9F5[0x03];                 /* +0x9F5, alignment padding */
};

/*
 * /target name-search context
 */

struct TargetNameSearchContext_candidate {
    uint32 typeMask;             // +0x00
    uint32 searchMode;           // +0x04
    char*  name;                 // +0x08
    int    nameLenOrLimit;       // +0x0C
    bool   useFullNameRealm;     // +0x10
    void*  playerOrContext;      // +0x14
    uint32 resultGuidLow;        // +0x18
    uint32 resultGuidHigh;       // +0x1C
    float  bestScoreDistance;    // +0x20
    uint32 extraFilter;          // +0x24
};



struct GuidPair_candidate {
    uint32 low;   /* +0x00 */
    uint32 high;  /* +0x04 */
};

struct ObjectClientGuidHashBucket_candidate {
    uint32 objectHashLinkOffset;              /* +0x00 */
    CGObject_C_candidate *prevOrSentinel; /* +0x04, provisional */
    CGObject_C_candidate *firstObject;    /* +0x08 */
};

struct ObjectClientContext_candidate {
    uint8 _pad000[0x1C];

    ObjectClientGuidHashBucket_candidate *guidHashBuckets; /* +0x1C */

    uint8 _pad020[0x04];

    uint32 guidHashMask;                                  /* +0x24 */

    uint8 _pad028[0x7C];

    uint32 enumLinkOffset;                                /* +0xA4 */
    CGObject_C_candidate *enumHeadPrevOrSentinel; /* +0xA8, provisional */
    CGObject_C_candidate *firstNode;            /* +0xAC */
};

struct ObjectClientTLS_candidate {
    uint8 _pad000[0x08];

    ObjectClientContext_candidate *objectContext;    /* +0x08 */
};

struct DBC_SpellShapeshiftRec_candidate {
    uint8 _pad000[0x10];

    ECreatureTypeId_candidate creatureTypeId;        /* +0x10 */
};

struct DBC_RacesRec_candidate {
    uint8 _pad000[0x20];

    ECreatureTypeId_candidate creatureTypeId;        /* +0x20 */
};

struct DBC_CreatureTypeRec_candidate {
    uint8 _pad000[0x10];

    ECreatureTypeId_candidate creatureTypeId;        /* +0x10, provisional fallback record field */
};


#endif /* WOW_STRUCTS_H */