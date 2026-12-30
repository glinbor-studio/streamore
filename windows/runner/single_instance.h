#ifndef RUNNER_SINGLE_INSTANCE_H_
#define RUNNER_SINGLE_INSTANCE_H_

// Returns true when this process should open its window. When Streamore is
// already open it brings that window, called |title|, to the front instead and
// returns false.
bool ClaimSingleInstance(const wchar_t* title);

#endif  // RUNNER_SINGLE_INSTANCE_H_
