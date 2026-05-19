ALTER TABLE "GarmentImage"
  ADD COLUMN "sortOrder" integer NOT NULL DEFAULT 0,
  ADD COLUMN "isPrimary" boolean NOT NULL DEFAULT false;

CREATE INDEX "GarmentImage_garmentId_sortOrder_idx" ON "GarmentImage"("garmentId", "sortOrder");
