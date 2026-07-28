# Pushes a document's extracted tags and line-list-derived connectivity into
# Neo4j as a proper knowledge graph: (:Tag)-[:CONNECTS_VIA]->(:Tag) edges
# built from the line list, so multi-hop questions ("what's downstream of
# XV-220 if it closes") become a graph traversal instead of a join query.
#
# Postgres remains the system of record for documents/tags/issues (simple,
# transactional, easy to reason about); Neo4j is a derived view optimized
# for traversal. Rebuilding it from Postgres at any time is always safe.
class Neo4jSyncService
  def initialize(document, driver: Neo4jSyncService.default_driver)
    @document = document
    @driver = driver
  end

  def self.default_driver
    Neo4j::Driver::GraphDatabase.driver(
      ENV.fetch("NEO4J_URL", "bolt://localhost:7687"),
      Neo4j::Driver::AuthTokens.basic(ENV.fetch("NEO4J_USER", "neo4j"), ENV.fetch("NEO4J_PASSWORD", "iqgraph_dev"))
    )
  end

  def call
    @driver.session do |session|
      session.write_transaction { |tx| sync(tx) }
    end
  end

  private

  def sync(tx)
    doc_id = @document.id

    # Clear this document's prior graph state before re-syncing (idempotent).
    tx.run("MATCH (t:Tag {document_id: $doc_id}) DETACH DELETE t", doc_id: doc_id)

    @document.tags.each do |tag|
      tx.run(
        "MERGE (t:Tag {document_id: $doc_id, value: $value}) " \
        "SET t.tag_type = $tag_type, t.conforms_to_standard = $conforms",
        doc_id: doc_id, value: tag.tag_value, tag_type: tag.tag_type, conforms: tag.conforms_to_standard
      )
    end

    @document.line_list_entries.each do |line|
      next if line.from_tag.blank? || line.to_tag.blank?

      tx.run(
        "MATCH (a:Tag {document_id: $doc_id, value: $from}), (b:Tag {document_id: $doc_id, value: $to}) " \
        "MERGE (a)-[r:CONNECTS_VIA]->(b) SET r.line_number = $line_number",
        doc_id: doc_id, from: line.from_tag, to: line.to_tag, line_number: line.line_number
      )
    end
  end
end
