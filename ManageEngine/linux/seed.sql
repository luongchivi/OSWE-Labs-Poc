-- Training rows for the AMUserResourcesSyncServlet range query.
-- The table, schema and application code come from the genuine product.
-- Inserting rows here only gives the lab the same observable "normal lookup"
-- output pattern as the course target.
BEGIN;

INSERT INTO am_userresourcestable (userid, resourceid)
SELECT s.userid, s.resourceid
FROM (VALUES
    (1, 101),
    (1, 102),
    (2, 201),
    (2, 202)
) AS s(userid, resourceid)
WHERE NOT EXISTS (
    SELECT 1
    FROM am_userresourcestable t
    WHERE t.userid = s.userid
      AND t.resourceid = s.resourceid
);

COMMIT;
