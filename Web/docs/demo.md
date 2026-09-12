# Demo

### Why build this demo?
For product hunt. When users go on product hunt, there needs to be a clear and engaging demonstration of the product's capabilities. 

Sure, the app is not built for browser users; its an app for iOS users; However, we can explain the concept via a web-based demo that showcases the core features and user experience. We actually have a web version of the app sitting in the `infinite-cassini/Misc` directory; A ionic/capacitor project. We could take snippets of that app to build a self-contained, isolated simulation of a Meadow app experience in the browser. It uses MapBox, but it also uses an old Supabase instance, which I would not be using here. Since we're using nuxt, a pinia store could be a great way to create a backend simulation of the app's data and interactions. For example, displaying user profiles, posts, and interactions as if they were coming from a real backend, but actually being managed entirely within the pinia store. This approach allows us to create a convincing demo without relying on outdated or external backend services.

### What Can a user do in the Demo?
- Interact with the Mapbox instance
- Find seeds planted around the predetermined location
- Plant a seed
- Like a seed
- Comment on a seed

### Limitations of the Demo
- The ionic/capacitor project is built with an old design. We will need to implement it using liquid glass design principles to match the current look and feel of the Meadow app. I did install a vue liquid glass library in this landing page.
- The demo needs to be visually contained in an iPhone bezel container to give users a realistic sense of how the app would look and feel on an actual device.
- Some interactive features may be limited or simulated due to the lack of a real backend, meaning certain actions might not have persistent effects.
- The demo may not fully capture the performance and responsiveness of the actual Meadow app on iOS devices.

### Considerations
- Build the app in a modular fashion. For example, a BaseTable component is build with a BaseTableTools, BaseTableHeaders, and BaseTableRows components, allowing for easier maintenance and reusability across different parts of the demo. We chain the specific child components by name, to the point where we have components like BaseTableToolsFilterButtons.vue.
- You do not need to build this using ionic/capacitor at all. Use the old app to extract the necessary logic/concepts, and then implement them using modern Vue and Nuxt practices to create a seamless and maintainable web-based demo.
- Consider using mock data and local state management to simulate backend interactions, ensuring that the demo remains fully functional without relying on external services.

### End Goal
You need to pretend to be a viscious, honest critic of the demo, providing candid feedback on its strengths and weaknesses, and suggesting improvements to make it more engaging and realistic for users. Focus on aspects such as user interface design, interactivity, performance, and overall user experience.

### Key Points to Evaluate
- Visual fidelity: How closely does the demo match the intended design of the Meadow app?
- Interactivity: Are all interactive elements functional and intuitive?
- Performance: Does the demo respond quickly and smoothly to user actions?
- Realism: Does the demo provide a convincing representation of the actual app experience?
- Maintainability: Is the code modular, well-structured, and easy to extend or modify?

You need to be able to answer "Hell yes!" to the following questions:
- Would i use this iOS app?
- Would i recommend this iOS app to others?
- Would i find this iOS app enjoyable and engaging to use?
- Would I pay for this iOS app?
- Would I continue using this iOS app over time?
- Would I feel confident recommending this iOS app to friends and family?
- Would I feel that this iOS app provides good value for the time and money invested?