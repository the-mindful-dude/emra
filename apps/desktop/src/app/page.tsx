const capabilities = [
  {
    number: "01",
    title: "Discover devices",
    description:
      "Bring trusted computers and mobile devices into one local cluster.",
  },
  {
    number: "02",
    title: "Allocate resources",
    description:
      "Set participation policies and keep each device within its own limits.",
  },
  {
    number: "03",
    title: "Dispatch workloads",
    description:
      "Send compatible tasks to workers and collect their results centrally.",
  },
];

export default function HomePage() {
  return (
    <main className="app-shell">
      <header className="app-header">
        <a className="brand" href="/" aria-label="EMRA Desktop home">
          <span className="brand-mark" aria-hidden="true">
            E
          </span>
          <span className="brand-copy">
            <span className="eyebrow">ELASTIC MEMORY &amp; RESOURCE ALLOCATOR</span>
            <span className="brand-name">EMRA Desktop</span>
          </span>
        </a>

        <div className="service-state" role="status" aria-live="polite">
          <span className="status-dot" />
          <span>Daemon integration pending</span>
        </div>
      </header>

      <section className="hero" aria-labelledby="welcome-title">
        <div className="hero-copy">
          <p className="eyebrow">LOCAL COMPUTE, COORDINATED</p>
          <h1 id="welcome-title">
            One cluster.
            <br />
            <span>Many capable devices.</span>
          </h1>
          <p className="hero-description">
            Coordinate the computing resources you already own. Connect
            compatible devices, apply resource policies, and distribute
            workloads that can benefit from parallel execution.
          </p>
          <div className="hero-note">
            <span className="note-indicator" />
            <span>
              Desktop foundation ready. Cluster management is under
              development.
            </span>
          </div>
        </div>

        <div className="cluster-card" aria-label="Illustration of a local EMRA cluster">
          <div className="cluster-card-header">
            <div>
              <p className="eyebrow">CLUSTER OVERVIEW</p>
              <h2>Local environment</h2>
            </div>
            <span className="local-badge">LOCAL</span>
          </div>

          <div className="cluster-diagram">
            <div className="coordinator-node">
              <span className="node-icon coordinator-icon" aria-hidden="true">
                ◈
              </span>
              <span>
                <strong>Coordinator</strong>
                <small>This computer</small>
              </span>
              <span className="node-role">CONTROL</span>
            </div>
            <div className="node-branches" aria-hidden="true">
              <span />
              <span />
              <span />
            </div>
            <div className="worker-nodes">
              <div className="worker-node">
                <span className="node-icon" aria-hidden="true">▣</span>
                <strong>Desktop</strong>
                <small>Worker</small>
              </div>
              <div className="worker-node">
                <span className="node-icon" aria-hidden="true">▤</span>
                <strong>Laptop</strong>
                <small>Worker</small>
              </div>
              <div className="worker-node">
                <span className="node-icon" aria-hidden="true">▯</span>
                <strong>Mobile</strong>
                <small>Worker</small>
              </div>
            </div>
          </div>
          <div className="cluster-card-footer">
            <span>Illustrative topology</span>
            <span>Not live device telemetry</span>
          </div>
        </div>
      </section>

      <section className="capabilities" aria-labelledby="capabilities-title">
        <div className="section-heading">
          <p className="eyebrow">THE WORKFLOW</p>
          <h2 id="capabilities-title">Compute, coordinated.</h2>
        </div>
        <div className="capability-grid">
          {capabilities.map((capability) => (
            <article className="capability-card" key={capability.number}>
              <span className="capability-number">{capability.number}</span>
              <h3>{capability.title}</h3>
              <p>{capability.description}</p>
            </article>
          ))}
        </div>
      </section>

      <footer className="app-footer">
        <span>EMRA Desktop · 0.1.0</span>
        <span>Local-first by design</span>
      </footer>
    </main>
  );
}
