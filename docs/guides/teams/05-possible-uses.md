# Possible uses, agent team organisation, and security issues

## 1. A new way to use AI agents in the enterprise

Integrating Orkeon into Microsoft Teams opens an interesting prospect: letting employees call on AI agent teams directly from their usual work environment.

The idea is not simply to make a chatbot available to employees. It is to build specialised agent teams, able to collaborate, to share out tasks, to use tools and to act on the company's resources.

An employee could then ask a team of agents for a piece of work as they would ask an internal department.

The possibilities are many, subject to the tools actually available, the integrations carried out and the authorisations granted.

## 2. Examples of possible agent teams

**Sales team**
- Preparing sales proposals.
- Researching information on customers.
- Analysing sales histories.
- Preparing customer visit reports.
- Tracking opportunities and follow-ups.
- Updating information in the sales tools.

**Project management team**
- Analysing project documents.
- Tracking tasks and deadlines.
- Identifying delays and risks.
- Preparing meeting minutes.
- Coordinating the people involved.
- Producing summaries for managers.

**IT support team**
- Receiving and qualifying requests.
- Searching the technical documentation.
- Diagnosing common problems.
- Preparing resolution procedures.
- Passing complex incidents to technicians.
- Tracking requests through to their resolution.

**Human resources team**
- Searching the internal procedures.
- Preparing administrative documents.
- Assisting employees with HR questions.
- Helping prepare recruitment.
- Following up staff files, within the limits of the authorisations.

**Administrative and documentary team**
- Filing and searching documents.
- Extracting information.
- Checking files.
- Preparing letters and reports.
- Checking consistency between several documents.
- Automating repetitive tasks.

**Management team**
- Consolidating performance indicators.
- Analysing reports.
- Preparing summaries.
- Identifying anomalies.
- Tracking objectives.
- Preparing dashboards and decision-support material.

These examples are possible uses, not a claim that all these functions are already operational in Orkeon. Whether they can be built depends on the connectors, the tools, the accessible data and the configuration work.

## 3. A possible organisation: IT as the gateway

It would be tempting to let each employee freely create their own agent teams.

But in a company, that freedom quickly raises questions of security, confidentiality and access management.

A more controlled organisation could work as follows:

1. An employee expresses a business need to IT.
2. IT identifies the data and the resources required.
3. The managers concerned approve the access.
4. The authorised tools and actions are defined.
5. The agent team is designed with its scope of action.
6. Tests check how it works and its limits.
7. The team is made available to the authorised users.

The employee expresses the need and uses the team. IT keeps control of the resources it can access.

This model would limit the spread of uncontrolled agents and keep an overall view of the automations deployed in the company.

## 4. Security: a central part of the architecture

A review of the public documentation of the Orkeon repository shows several technical security mechanisms:

- A virtual file system that limits the folders that can be accessed.
- Read and write rights on the mounted resources.
- Restrictions on the accounts and the connected tools.
- Limitations on the possible actions, in particular for e-mails and storage spaces.
- Mechanisms to control tool calls.
- Protections against certain prompt injections.
- Logging and audit capabilities.
- Containment mechanisms for certain code executions.

These elements show that Orkeon does not rely only on the instructions given to the agents. Some of the restrictions are built into the infrastructure and can be enforced technically when an operation runs.

A documented mechanism is not necessarily an active one: some are optional, depend on the configuration of the host or require a specific integration.

## 5. Individual rights management: a first experiment

As part of its trials with Orkeon and Microsoft Teams, the experiment presented here already relies on a directory that links identities to roles and authorisations.

The aim is not to limit rights to a simple membership of a department. The identity of the person who calls on the bot is taken into account and matched against the identity and access information of the Microsoft environment.

The directory file used for the experiment distinguishes in particular:

- The Microsoft tenant.
- The Orkeon application and the permissions it uses.
- The Orkeon Host bot.
- The owner authorised to interact with the bot, declared in `AllowedUserIds`.
- A second account, created to check that an unauthorised person is refused access.

This setup makes it possible in particular to test the access control of the bot: a person who is not among the authorised users must not be able to use it.

This experiment illustrates an approach in which the identity of the user is taken into account independently of the bot they call on.

This control of access to the bot is not a full management of document authorisations: checking that a person can use a bot does not automatically mean that they can read all the documents that bot has access to.

The principle is this:

**Rights must follow the user, and not simply the agent team they use.**

This approach could rely on the company directory, Microsoft Entra ID identities and the authorisations defined in the Microsoft environment.

## 6. The problem encountered: confidentiality in Teams conversations

Managing individual rights does not by itself solve all confidentiality problems.

A concrete case was identified during the trials:

- A user has the rights needed to read a confidential document.
- They ask a bot for that document in a shared Teams channel.
- The bot retrieves the document correctly, since the user is authorised to read it.
- But the bot answers in the shared channel.
- The other members of that channel can then potentially read the answer or access the document passed on.

The initial authorisation worked. Yet the information was passed to people whose rights were not necessarily checked.

This is an essential distinction:

**Authorisation to read a piece of information is not authorisation to communicate it to all the participants of a conversation.**

The problem therefore no longer concerns only the identity of the person making the request. It also concerns the recipients to whom the bot passes on the result.

## 7. A possible solution: giving each channel a confidentiality scope

One possible solution is to supplement individual rights with confidentiality rules attached to Teams channels.

It could rely on three successive checks:

**First check: the user**

The system checks that the person making the request is authorised to read the document.

**Second check: the channel**

The system checks that the confidentiality level of the document is compatible with the channel in which the request was made.

For example, a confidential HR document could be readable in a specifically authorised HR space, but could not be published in a general channel.

**Third check: the recipients**

The system checks, where possible, that the members likely to receive the answer are themselves authorised to know that information.

If the conditions are not met, the bot must not publish the document in the shared channel.

It could then offer a private answer to the user who made the request, provided that this private answer is technically available and that its recipients are properly checked.

This solution would keep the individual rights already in place while adding protection against accidental disclosure.

It would also have to deal with the way Teams channels work: their members can change, some spaces can host guests and document authorisations do not necessarily match simple membership of a channel.

The channel is therefore an additional check, not a substitute for individual rights.

## 8. Another risk: the isolation of conversations and memories

Confidentiality does not concern only documents passed on directly.

It is also necessary to prevent information obtained in an individual conversation from being kept in a shared context and disclosed to another user.

The histories, the memories and the contexts used by the agents must therefore be isolated or subject to suitable access rules.

It is also necessary to control the transfers of information between agents: an agent that has legitimately obtained a document for Paul must not be able to pass its content to another agent that would then hand it to Karim without checking.

Security must therefore cover the whole path of the information, from the moment it is read to the moment it is shared.

## 9. Are individual rights too complex to administer?

A fully manual management of rights person by person would indeed be heavy.

But there are intermediate approaches.

Companies can combine:
- Groups corresponding to departments.
- Roles corresponding to responsibilities.
- Additional rules linked to the nature of the documents.
- Individual exceptions where necessary.

The aim would be to keep administration reasonable while allowing finer authorisations than a simple split by department.

Individual rights can thus be inherited from groups or roles, then refined by specific rules.

What matters is to have a centralised, consistent and maintainable system, rather than having to configure each agent manually for each user.

## 10. Does Orkeon have an architectural advantage?

A review of the public repository shows the existence of concrete mechanisms to control resources, tools and agent execution.

This is an interesting point, because security does not rest only on the model's behaviour: several protections are built into the infrastructure.

The experiment with Teams adds another dimension: the identity of the user and the Microsoft authorisations can be taken into account in the control of access to the bot.

It would however be premature to claim that Orkeon has an exclusive advantage over its competitors.

Platforms such as Microsoft Copilot Studio and other enterprise agent solutions also have mechanisms for governance, identity and access control.

To establish a real competitive advantage, it would be necessary to compare concretely:
- The granularity of permissions.
- The way rights are applied to each operation.
- The propagation of the user's identity.
- The isolation of conversations and memories.
- The control of transfers between agents.
- The management of the confidentiality of answers in shared channels.
- The traceability and revocation of authorisations.
- The ease of administration for an IT department.

The question is therefore not whether Orkeon is the only one to secure its agents, but how far its architecture makes it possible to control precisely what each agent can do, on which resources, on whose behalf and to which recipients.

## 11. Conclusion

The potential interest of Orkeon in Teams goes well beyond that of a simple conversational assistant.

A company could consider making specialised agent teams available, integrated into its processes and accessible from Teams.

IT could keep control of the resources, the tools and the authorisations, while employees would express their business needs directly to the agent teams.

A first experiment already shows how to combine a directory, Microsoft identities and rules of access to the bot.

The problem encountered in shared channels nevertheless reveals an additional difficulty: it is necessary to protect not only access to the information, but also its dissemination.

One option is to combine individual rights with confidentiality rules specific to channels, with a check on the recipients and, if necessary, a private answer.

Orkeon already documents several interesting technical building blocks for building this type of environment. How individual rights, confidential conversations, shared answers and isolated memories work together still has to be examined and validated technically.

The opportunity is real, but it must be assessed on the basis of verified features and concrete tests, not on architectural promises.

---

**Method note:** this document distinguishes the mechanisms described in Orkeon's public repository, the elements of the experiment carried out with Teams, and the changes it proposes. It is neither a security audit nor a validation for production use.

**Repository studied:** https://github.com/Orkeon/orkeon

**Elements of the experiment:** directory file `directory.csv`, which is not published here, in particular the entries relating to the tenant, the Orkeon application, Orkeon Host, the authorised owner and the second account.

**Particularly relevant documentation:**
- `SECURITY.md` and `SECURITY.fr.md`
- `docs/reference/configuration.md`
- `docs/architecture/vfs-compliance.md`
