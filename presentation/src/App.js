import React, { useEffect, useState } from 'react';
import { ChevronLeft, ChevronRight, ArrowRight } from 'lucide-react';

// Meeting with Rakesh (WP3), 7 December, 30 min: high-level walkthrough of
// dep-dlm-deployment and options for WP3 alignment. ~10 min of slides, rest
// discussion. Speaker notes: SPEAKER_NOTES.md.

const slides = [
  {
    type: 'content',
    title: 'What dep-dlm-deployment Is',
    content: [
      {
        heading: 'Purpose',
        text: 'Deploy the DEP data management stack the same way for every RI and e-infrastructure'
      },
      {
        heading: 'Stack',
        text: 'Rucio, FTS, OPA policies (ODRL tiers), usage reporter (→ ARGO Accounting), observability'
      },
      {
        heading: 'Principles',
        text: 'Upstream charts and images with thin DEP overlays · minimal, documented patches · everything in Git'
      },
      {
        heading: 'Data path',
        text: 'Data never flows through the stack: third-party copies directly between storage endpoints (e.g. WebDAV); Rucio and FTS only orchestrate and keep metadata'
      }
    ]
  },

  {
    type: 'flow',
    title: 'From Testbed to Deployment',
    steps: [
      { label: 'Testbed', detail: 'Validate architecture, E2E tests' },
      { label: 'Promote', detail: 'Pin images, charts, policy bundle' },
      { label: 'Release', detail: 'Git tag, e.g. v0.3.0' },
      { label: 'Environments', detail: 'One per RI, e.g. enes-stg' }
    ],
    facts: [
      'Every release records its components and CI evidence (PROMOTION.md)',
      'Operators pick a tag; upgrades are a pin change in Git'
    ]
  },

  {
    type: 'flow',
    title: 'How a Deployment Works',
    steps: [
      { label: 'Node', detail: 'Cloud (GKE) or a single VM / bare-metal node' },
      { label: 'Install', detail: 'Kubernetes (kubeadm), PostgreSQL, Vault, Argo CD' },
      { label: 'Argo CD', detail: 'Syncs the environment from Git' },
      { label: 'Services', detail: 'Rucio, FTS, OPA, reporter, metrics/logs' }
    ],
    facts: [
      'No existing Kubernetes needed: everything installs on one node (4 vCPU, 16 GB RAM, 100 GB disk)',
      'Runs as a service on the e-infra that RIs connect to, not something users deploy',
      'e-infra trial from mid-January on a TU Wien VM (tbc): we set it up, operators replicate from the docs if capacity allows'
    ]
  },

  {
    type: 'compare',
    title: 'Aligning with WP3',
    left: {
      heading: 'DEP DLM today',
      items: ['Containers on Kubernetes', 'GitOps (Argo CD), versioned releases', 'Long-running services']
    },
    right: {
      heading: 'WP3 today',
      items: ['Containerised frameworks', 'Deployed via interLink', 'e-infra split per use case (e.g. SUC1 with Rucio)']
    },
    options: [
      { name: 'A: separate, same structure', text: 'WP3 mirrors our repos and conventions (dep-<wp3>-containers, -charts if services, -deployment)' },
      { name: 'B: shared dep-deployment', text: 'One release and set of environments for the whole DEP stack (DLM + WP3); images and charts stay in each side\'s repos' }
    ],
    open: 'Open: does interLink fit next to Argo CD? Which WP3 parts are services vs jobs? Who operates what on the e-infra (e-infra or RI operators)?'
  }
];

function List({ items, color }) {
  return (
    <ul className="space-y-3">
      {items.map((item, idx) => (
        <li key={idx} className="text-lg text-gray-700 flex items-start">
          <span className={`${color} mr-3`}>▸</span>
          <span>{item}</span>
        </li>
      ))}
    </ul>
  );
}

function App() {
  const [currentSlide, setCurrentSlide] = useState(0);
  const nextSlide = () => setCurrentSlide((i) => Math.min(i + 1, slides.length - 1));
  const prevSlide = () => setCurrentSlide((i) => Math.max(i - 1, 0));

  useEffect(() => {
    const onKey = (e) => {
      if (e.key === 'ArrowRight' || e.key === 'PageDown') nextSlide();
      if (e.key === 'ArrowLeft' || e.key === 'PageUp') prevSlide();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, []);

  const slide = slides[currentSlide];

  return (
    <div className="w-full h-screen bg-white flex flex-col relative">
      {/* Header with logos */}
      <div className="absolute top-0 left-0 right-0 flex justify-between items-start p-6 z-10">
        <img src="/assets/ri-scale-logo-top-left.png" alt="RI-SCALE Logo" className="h-16 w-auto" />
        <img src="/assets/logo-top-right.png" alt="Decorative graphics" className="h-20 w-auto" />
      </div>

      {/* Footer with EU funding logo */}
      <div className="absolute bottom-14 left-0 p-6 z-10">
        <img src="/assets/funded-bottom-left.png" alt="Funded by the European Union" className="h-8 w-auto" />
      </div>

      {/* Slide Content */}
      <div className="flex-1 flex items-center justify-center p-8 pt-24 pb-20 overflow-y-auto">
        <div className="w-full max-w-5xl slide-content">
          <p className="text-sm uppercase tracking-wide text-gray-500 mb-2">
            DEP DLM Deployment · WP3 alignment
          </p>

          {slide.type === 'content' && (
            <div className="space-y-6">
              <h2 className="text-4xl font-bold text-gray-900 mb-8">{slide.title}</h2>
              {slide.content.map((item) => (
                <div key={item.heading} className="bg-gray-50 p-6 rounded-lg border border-gray-200">
                  <h3 className="text-2xl font-semibold text-orange-400 mb-3">{item.heading}</h3>
                  <p className="text-lg text-gray-700">{item.text}</p>
                </div>
              ))}
            </div>
          )}

          {slide.type === 'flow' && (
            <div className="space-y-8">
              <h2 className="text-4xl font-bold text-gray-900 mb-8">{slide.title}</h2>
              <div className="flex items-stretch gap-2">
                {slide.steps.map((step, idx) => (
                  <React.Fragment key={step.label}>
                    <div className="flex-1 bg-gray-50 p-4 rounded-lg border border-gray-200 text-center">
                      <h3 className="text-xl font-semibold text-orange-400 mb-2">{step.label}</h3>
                      <p className="text-base text-gray-700">{step.detail}</p>
                    </div>
                    {idx < slide.steps.length - 1 && (
                      <div className="flex items-center text-orange-400">
                        <ArrowRight size={28} />
                      </div>
                    )}
                  </React.Fragment>
                ))}
              </div>
              <List items={slide.facts} color="text-orange-500" />
            </div>
          )}

          {slide.type === 'compare' && (
            <div className="space-y-6">
              <h2 className="text-4xl font-bold text-gray-900 mb-6">{slide.title}</h2>
              <div className="grid grid-cols-2 gap-8">
                <div className="bg-green-50 p-6 rounded-lg border border-green-200">
                  <h3 className="text-2xl font-semibold text-green-700 mb-4">{slide.left.heading}</h3>
                  <List items={slide.left.items} color="text-green-500" />
                </div>
                <div className="bg-amber-50 p-6 rounded-lg border border-amber-200">
                  <h3 className="text-2xl font-semibold text-amber-700 mb-4">{slide.right.heading}</h3>
                  <List items={slide.right.items} color="text-amber-500" />
                </div>
              </div>
              <div className="grid grid-cols-2 gap-8">
                {slide.options.map((opt) => (
                  <div key={opt.name} className="bg-gray-50 p-4 rounded-lg border border-gray-200">
                    <h3 className="text-xl font-semibold text-orange-400 mb-1">{opt.name}</h3>
                    <p className="text-lg text-gray-700">{opt.text}</p>
                  </div>
                ))}
              </div>
              <p className="text-lg text-gray-600 italic">{slide.open}</p>
            </div>
          )}
        </div>
      </div>

      {/* Navigation */}
      <div className="bg-gray-100 border-t border-gray-300 p-4 flex items-center justify-between relative z-20">
        <button
          onClick={prevSlide}
          disabled={currentSlide === 0}
          className="flex items-center gap-2 px-4 py-2 bg-orange-400 text-white rounded-lg disabled:opacity-30 disabled:cursor-not-allowed hover:bg-orange-700 transition"
        >
          <ChevronLeft size={20} />
          Previous
        </button>
        <div className="text-gray-600">Slide {currentSlide + 1} of {slides.length}</div>
        <button
          onClick={nextSlide}
          disabled={currentSlide === slides.length - 1}
          className="flex items-center gap-2 px-4 py-2 bg-orange-400 text-white rounded-lg disabled:opacity-30 disabled:cursor-not-allowed hover:bg-orange-700 transition"
        >
          Next
          <ChevronRight size={20} />
        </button>
      </div>
    </div>
  );
}

export default App;
