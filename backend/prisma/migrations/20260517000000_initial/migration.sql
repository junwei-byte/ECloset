CREATE EXTENSION IF NOT EXISTS "pgcrypto";

CREATE OR REPLACE FUNCTION uuidv7()
RETURNS uuid
LANGUAGE sql
VOLATILE
AS $$
  SELECT gen_random_uuid();
$$;

CREATE TYPE "AuthProvider" AS ENUM ('Apple', 'Email');
CREATE TYPE "HouseholdRole" AS ENUM ('Admin', 'Member');
CREATE TYPE "InvitationStatus" AS ENUM ('Pending', 'Accepted', 'Revoked', 'Expired');
CREATE TYPE "DictionaryType" AS ENUM ('Category', 'Season', 'FitStatus', 'GarmentState');
CREATE TYPE "DictionaryScope" AS ENUM ('System', 'Household');
CREATE TYPE "GarmentFitStatus" AS ENUM ('TooLarge', 'Fits', 'TooSmall', 'Unknown');
CREATE TYPE "GarmentLifecycleState" AS ENUM ('InCloset', 'ToWash', 'LentOut', 'DeclutterCandidate');
CREATE TYPE "ImageLifecycleState" AS ENUM ('Active', 'PendingDeletion', 'Deleted');

CREATE TABLE "User" (
  "id" uuid PRIMARY KEY DEFAULT uuidv7(),
  "displayName" text,
  "createdAt" timestamptz NOT NULL DEFAULT now(),
  "updatedAt" timestamptz NOT NULL DEFAULT now(),
  "deletedAt" timestamptz,
  "version" integer NOT NULL DEFAULT 1
);

CREATE TABLE "UserIdentity" (
  "id" uuid PRIMARY KEY DEFAULT uuidv7(),
  "userId" uuid NOT NULL REFERENCES "User"("id"),
  "provider" "AuthProvider" NOT NULL,
  "providerSubject" text NOT NULL,
  "email" text,
  "createdAt" timestamptz NOT NULL DEFAULT now(),
  "updatedAt" timestamptz NOT NULL DEFAULT now(),
  "deletedAt" timestamptz,
  "version" integer NOT NULL DEFAULT 1,
  UNIQUE ("provider", "providerSubject")
);

CREATE TABLE "Household" (
  "id" uuid PRIMARY KEY DEFAULT uuidv7(),
  "name" text NOT NULL,
  "createdAt" timestamptz NOT NULL DEFAULT now(),
  "updatedAt" timestamptz NOT NULL DEFAULT now(),
  "deletedAt" timestamptz,
  "version" integer NOT NULL DEFAULT 1
);

CREATE TABLE "HouseholdMembership" (
  "id" uuid PRIMARY KEY DEFAULT uuidv7(),
  "householdId" uuid NOT NULL REFERENCES "Household"("id"),
  "userId" uuid NOT NULL REFERENCES "User"("id"),
  "role" "HouseholdRole" NOT NULL,
  "createdAt" timestamptz NOT NULL DEFAULT now(),
  "updatedAt" timestamptz NOT NULL DEFAULT now(),
  "deletedAt" timestamptz,
  "version" integer NOT NULL DEFAULT 1,
  UNIQUE ("householdId", "userId")
);

CREATE TABLE "HouseholdInvitation" (
  "id" uuid PRIMARY KEY DEFAULT uuidv7(),
  "householdId" uuid NOT NULL REFERENCES "Household"("id"),
  "token" text NOT NULL UNIQUE,
  "expiresAt" timestamptz NOT NULL,
  "inviterUserId" uuid NOT NULL REFERENCES "User"("id"),
  "inviteeIdentifier" text NOT NULL,
  "status" "InvitationStatus" NOT NULL DEFAULT 'Pending',
  "createdAt" timestamptz NOT NULL DEFAULT now(),
  "updatedAt" timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE "FamilyMember" (
  "id" uuid PRIMARY KEY DEFAULT uuidv7(),
  "householdId" uuid NOT NULL REFERENCES "Household"("id"),
  "displayName" text NOT NULL,
  "avatarColor" text,
  "sortOrder" integer NOT NULL DEFAULT 0,
  "createdAt" timestamptz NOT NULL DEFAULT now(),
  "updatedAt" timestamptz NOT NULL DEFAULT now(),
  "deletedAt" timestamptz,
  "version" integer NOT NULL DEFAULT 1
);

CREATE TABLE "StorageNode" (
  "id" uuid PRIMARY KEY DEFAULT uuidv7(),
  "householdId" uuid NOT NULL REFERENCES "Household"("id"),
  "parentId" uuid REFERENCES "StorageNode"("id"),
  "name" text NOT NULL,
  "fullPath" text NOT NULL,
  "pathDepth" integer NOT NULL,
  "sortOrder" integer NOT NULL DEFAULT 0,
  "createdAt" timestamptz NOT NULL DEFAULT now(),
  "updatedAt" timestamptz NOT NULL DEFAULT now(),
  "deletedAt" timestamptz,
  "version" integer NOT NULL DEFAULT 1
);

CREATE TABLE "DictionaryEntry" (
  "id" uuid PRIMARY KEY DEFAULT uuidv7(),
  "householdId" uuid REFERENCES "Household"("id"),
  "type" "DictionaryType" NOT NULL,
  "scope" "DictionaryScope" NOT NULL,
  "key" text NOT NULL,
  "label" text NOT NULL,
  "isSystem" boolean NOT NULL DEFAULT false,
  "isHidden" boolean NOT NULL DEFAULT false,
  "sortOrder" integer NOT NULL DEFAULT 0,
  "createdAt" timestamptz NOT NULL DEFAULT now(),
  "updatedAt" timestamptz NOT NULL DEFAULT now(),
  "deletedAt" timestamptz,
  "version" integer NOT NULL DEFAULT 1
);

CREATE TABLE "Garment" (
  "id" uuid PRIMARY KEY DEFAULT uuidv7(),
  "householdId" uuid NOT NULL REFERENCES "Household"("id"),
  "familyMemberId" uuid NOT NULL REFERENCES "FamilyMember"("id"),
  "storageNodeId" uuid NOT NULL REFERENCES "StorageNode"("id"),
  "name" text NOT NULL,
  "categoryKey" text NOT NULL,
  "seasonKeys" text[] NOT NULL,
  "sizeNote" text,
  "fitStatus" "GarmentFitStatus" NOT NULL DEFAULT 'Unknown',
  "currentState" "GarmentLifecycleState" NOT NULL DEFAULT 'InCloset',
  "createdAt" timestamptz NOT NULL DEFAULT now(),
  "updatedAt" timestamptz NOT NULL DEFAULT now(),
  "deletedAt" timestamptz,
  "version" integer NOT NULL DEFAULT 1
);

CREATE TABLE "GarmentImage" (
  "id" uuid PRIMARY KEY DEFAULT uuidv7(),
  "householdId" uuid NOT NULL REFERENCES "Household"("id"),
  "garmentId" uuid NOT NULL REFERENCES "Garment"("id"),
  "objectKey" text NOT NULL,
  "thumbnailSmallKey" text NOT NULL,
  "thumbnailMediumKey" text NOT NULL,
  "contentType" text NOT NULL,
  "width" integer NOT NULL,
  "height" integer NOT NULL,
  "lifecycleState" "ImageLifecycleState" NOT NULL DEFAULT 'Active',
  "createdAt" timestamptz NOT NULL DEFAULT now(),
  "updatedAt" timestamptz NOT NULL DEFAULT now(),
  "deletedAt" timestamptz,
  "version" integer NOT NULL DEFAULT 1
);

CREATE TABLE "GarmentStateHistory" (
  "id" uuid PRIMARY KEY DEFAULT uuidv7(),
  "householdId" uuid NOT NULL REFERENCES "Household"("id"),
  "garmentId" uuid NOT NULL REFERENCES "Garment"("id"),
  "previousState" "GarmentLifecycleState",
  "newState" "GarmentLifecycleState" NOT NULL,
  "actorUserId" uuid REFERENCES "User"("id"),
  "changedAt" timestamptz NOT NULL DEFAULT now(),
  "createdAt" timestamptz NOT NULL DEFAULT now(),
  "updatedAt" timestamptz NOT NULL DEFAULT now(),
  "deletedAt" timestamptz,
  "version" integer NOT NULL DEFAULT 1
);

CREATE TABLE "SyncMetadata" (
  "id" uuid PRIMARY KEY DEFAULT uuidv7(),
  "householdId" uuid NOT NULL REFERENCES "Household"("id"),
  "entityName" text NOT NULL,
  "lastSyncedAt" timestamptz,
  "updatedAt" timestamptz NOT NULL DEFAULT now(),
  "createdAt" timestamptz NOT NULL DEFAULT now(),
  "deletedAt" timestamptz,
  "version" integer NOT NULL DEFAULT 1,
  UNIQUE ("householdId", "entityName")
);

CREATE INDEX "UserIdentity_userId_idx" ON "UserIdentity"("userId");
CREATE INDEX "HouseholdMembership_householdId_idx" ON "HouseholdMembership"("householdId");
CREATE INDEX "HouseholdMembership_userId_idx" ON "HouseholdMembership"("userId");
CREATE INDEX "HouseholdInvitation_householdId_idx" ON "HouseholdInvitation"("householdId");
CREATE INDEX "FamilyMember_householdId_idx" ON "FamilyMember"("householdId");
CREATE INDEX "StorageNode_householdId_idx" ON "StorageNode"("householdId");
CREATE INDEX "StorageNode_parentId_idx" ON "StorageNode"("parentId");
CREATE INDEX "Garment_householdId_idx" ON "Garment"("householdId");
CREATE INDEX "Garment_familyMemberId_idx" ON "Garment"("familyMemberId");
CREATE INDEX "Garment_storageNodeId_idx" ON "Garment"("storageNodeId");
CREATE INDEX "GarmentImage_householdId_idx" ON "GarmentImage"("householdId");
CREATE INDEX "GarmentImage_garmentId_idx" ON "GarmentImage"("garmentId");
CREATE INDEX "GarmentStateHistory_householdId_idx" ON "GarmentStateHistory"("householdId");
CREATE INDEX "GarmentStateHistory_garmentId_idx" ON "GarmentStateHistory"("garmentId");
CREATE INDEX "SyncMetadata_householdId_idx" ON "SyncMetadata"("householdId");
