import "./App.css";

function App() {
  return (
    <main className="app-shell">
      <header className="app-header">
        <div className="brand-mark" aria-hidden="true">E</div>
        <div>
          <p className="eyebrow">ELASTIC MEMORY &amp; RESOURCE ALLOCATOR</p>
          <h1>EMRA Desktop</h1>
        </div>
        <span className="status-pill">
          <span className="status-dot" />
          Service not connected
        </span>
      </header>

      <section className="welcome-panel" aria-labelledby="welcome-title">
        <p className="eyebrow">LOCAL COMPUTE, COORDINATED</p>
        <h2 id="welcome-title">Your cluster control center</h2>
        <p>
          Connect to EMRA-D to inspect devices, manage resource policies, and
          submit supported workloads. The desktop shell is ready; coordinator
          integration is the next implementation step.
        </p>
      </section>

      <footer className="app-footer">
        <span>EMRA Desktop · 0.1.0</span>
        <span>Local-first by design</span>
      </footer>
    </main>
  );
}

export default App;
