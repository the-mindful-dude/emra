import "./App.css";
import {useEffect, useState} from "react";

function App() {
    const [connected, setConnected] = useState(false)

    const connect = async () => {

        try {
            const response = await fetch(" http://127.0.0.1:4765")

            const data = await response.json()

            console.log(`Daemon Response: ${data}`)

            if (data?.state === "ready"){
                setConnected(true);
                return;
            }

            setConnected(false)
        }catch (e: any) {
            console.log(e?.message)
            setConnected(false);
        }
    }

    useEffect(() => {
        connect()
    }, [setConnected]);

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
            {connected ? "Service connected" : " Service not connected"}
        </span>
      </header>

      <section className="welcome-panel" aria-labelledby="welcome-title">
        <p className="eyebrow">LOCAL COMPUTE, COORDINATED</p>
        <h2 id="welcome-title">Your cluster control center.</h2>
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
